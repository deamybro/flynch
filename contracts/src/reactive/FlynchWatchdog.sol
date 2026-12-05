// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { AbstractReactive } from "reactive-lib/base/AbstractReactive.sol";
import { IReactive } from "reactive-lib/interfaces/IReactive.sol";
import { ISystemContract } from "reactive-lib/interfaces/ISystemContract.sol";
import { FlynchControl } from "../chain/FlynchControl.sol";
import { FlynchTypes } from "../shared/FlynchTypes.sol";

/// @notice Retries state commands that have not been acknowledged by both destinations.
contract FlynchWatchdog is AbstractReactive {
    uint256 public constant BASE_SEPOLIA = 84_532;
    uint256 public constant UNICHAIN_SEPOLIA = 1_301;
    address public constant CRON_EMITTER = 0x0000000000000000000000000000000000fffFfF;
    uint256 public constant CRON10_TOPIC =
        0x04463f7c1651e6b9774d7f85c85bb94654e3c46ca79b0c16fb16d4183307b687;
    uint256 public constant COMMAND_TOPIC = uint256(
        keccak256("CommandRequested(bytes32,address,uint64,uint8,uint64,uint64,uint256,uint256)")
    );
    uint256 public constant ACK_TOPIC = uint256(keccak256("Ack(bytes32,uint256,bool)"));

    struct Pending {
        address maker;
        FlynchTypes.MakerState state;
        uint64 expiry;
        uint64 epoch;
        uint64 sequence;
        uint64 lastAttempt;
        uint8 attempts;
        uint256 restrictedMaxFill;
        uint256 triggerTime;
        bool baseAck;
        bool unichainAck;
        bool stuck;
        bool completed;
    }

    address public immutable desk;
    address public immutable baseControl;
    address public immutable unichainControl;
    mapping(bytes32 commandId => Pending) public pending;
    bytes32[] public commandIds;
    uint256 public activeCommands;
    bool public retryCronActive;

    event Retried(bytes32 indexed commandId, uint8 attempt, uint64 gasLimit);
    event Stuck(bytes32 indexed commandId);

    constructor(address desk_, address baseControl_, address unichainControl_) AbstractReactive() {
        desk = desk_;
        baseControl = baseControl_;
        unichainControl = unichainControl_;
        SYSTEM.subscribe(
            block.chainid,
            desk_,
            COMMAND_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
        SYSTEM.subscribe(
            BASE_SEPOLIA,
            baseControl_,
            ACK_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
        SYSTEM.subscribe(
            UNICHAIN_SEPOLIA,
            unichainControl_,
            ACK_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    function react(IReactive.LogRecord calldata log_) external onlySystem {
        if (log_.contractAddress == desk && log_.topic0 == COMMAND_TOPIC) {
            _queue(log_);
        } else if (log_.topic0 == ACK_TOPIC) {
            _ack(log_);
        } else if (log_.contractAddress == CRON_EMITTER && log_.topic0 == CRON10_TOPIC) {
            _retry();
        }
    }

    function _queue(IReactive.LogRecord calldata log_) internal {
        bytes32 commandId = bytes32(log_.topic1);
        if (pending[commandId].attempts != 0) return;
        address maker = address(uint160(log_.topic2));
        (
            uint64 epoch,
            FlynchTypes.MakerState state,
            uint64 expiry,
            uint64 sequence,
            uint256 restrictedMaxFill,
            uint256 triggerTime
        ) = abi.decode(
            log_.data,
            (uint64, FlynchTypes.MakerState, uint64, uint64, uint256, uint256)
        );
        pending[commandId] = Pending({
            maker: maker,
            state: state,
            expiry: expiry,
            epoch: epoch,
            sequence: sequence,
            lastAttempt: uint64(block.timestamp),
            attempts: 1,
            restrictedMaxFill: restrictedMaxFill,
            triggerTime: triggerTime,
            baseAck: false,
            unichainAck: false,
            stuck: false,
            completed: false
        });
        commandIds.push(commandId);
        ++activeCommands;
        if (!retryCronActive) {
            retryCronActive = true;
            SYSTEM.subscribe(
                block.chainid,
                CRON_EMITTER,
                CRON10_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
        }
    }

    function _ack(IReactive.LogRecord calldata log_) internal {
        bytes32 commandId = bytes32(log_.topic1);
        Pending storage item = pending[commandId];
        if (item.attempts == 0) return;
        uint256 chainId = log_.topic2;
        if (chainId == BASE_SEPOLIA && log_.contractAddress == baseControl) item.baseAck = true;
        if (chainId == UNICHAIN_SEPOLIA && log_.contractAddress == unichainControl) {
            item.unichainAck = true;
        }
        if (item.baseAck && item.unichainAck && !item.completed) {
            item.completed = true;
            if (activeCommands != 0) --activeCommands;
            _disableCronIfIdle();
        }
    }

    function _retry() internal {
        uint256 handled;
        for (uint256 i; i < commandIds.length && handled < 8; ++i) {
            bytes32 commandId = commandIds[i];
            Pending storage item = pending[commandId];
            if (item.completed || item.stuck) continue;
            if (block.timestamp < item.lastAttempt + 10 seconds) continue;
            if (item.attempts >= 3) {
                item.stuck = true;
                if (activeCommands != 0) --activeCommands;
                emit Stuck(commandId);
                ++handled;
                continue;
            }
            uint64 gasLimit = item.attempts == 1 ? 650_000 : 800_000;
            if (!item.baseAck) _send(BASE_SEPOLIA, baseControl, commandId, item, gasLimit);
            if (!item.unichainAck) {
                _send(UNICHAIN_SEPOLIA, unichainControl, commandId, item, gasLimit);
            }
            ++item.attempts;
            item.lastAttempt = uint64(block.timestamp);
            emit Retried(commandId, item.attempts, gasLimit);
            ++handled;
        }
        _disableCronIfIdle();
    }

    function _disableCronIfIdle() internal {
        if (activeCommands == 0 && retryCronActive) {
            retryCronActive = false;
            SYSTEM.unsubscribe(
                block.chainid,
                CRON_EMITTER,
                CRON10_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
        }
    }

    function _send(
        uint256 chainId_,
        address control_,
        bytes32 commandId_,
        Pending storage item_,
        uint64 gasLimit_
    ) internal {
        bytes memory payload = abi.encodeWithSelector(
            FlynchControl.retrySetState.selector,
            address(0),
            commandId_,
            item_.maker,
            item_.state,
            item_.expiry,
            item_.epoch,
            item_.sequence,
            item_.restrictedMaxFill,
            item_.triggerTime
        );
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: chainId_,
                recipient: control_,
                gasLimit: gasLimit_,
                payload: payload
            })
        );
    }
}
