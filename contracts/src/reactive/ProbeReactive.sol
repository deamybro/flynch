// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { AbstractReactive } from "reactive-lib/base/AbstractReactive.sol";
import { IReactive } from "reactive-lib/interfaces/IReactive.sol";
import { ISystemContract } from "reactive-lib/interfaces/ISystemContract.sol";
import { ProbeReceiver } from "../chain/ProbeReceiver.sol";

contract ProbeReactive is AbstractReactive {
    // The callback proxy keeps gas for accounting and settlement. The receiver
    // performs four first-time storage writes, so 200k is too close to the
    // proxy overhead on Unichain Sepolia.
    uint64 public constant CALLBACK_GAS_LIMIT = 500_000;
    uint256 public constant PING_TOPIC = uint256(keccak256("Ping(bytes32,uint256)"));

    uint256 public immutable originChainId;
    address public immutable emitter;
    uint256 public immutable destinationChainId;
    address public immutable receiver;

    error UnexpectedLog(uint256 chainId, address emitter, uint256 topic0);
    error InvalidAddress();

    constructor(
        uint256 originChainId_,
        address emitter_,
        uint256 destinationChainId_,
        address receiver_
    ) {
        if (emitter_ == address(0) || receiver_ == address(0)) {
            revert InvalidAddress();
        }
        originChainId = originChainId_;
        emitter = emitter_;
        destinationChainId = destinationChainId_;
        receiver = receiver_;
        SYSTEM.subscribe(
            originChainId_, emitter_, PING_TOPIC, REACTIVE_IGNORE, REACTIVE_IGNORE, REACTIVE_IGNORE
        );
    }

    function react(IReactive.LogRecord calldata log_) external onlySystem {
        if (
            log_.chainId != originChainId || log_.contractAddress != emitter
                || log_.topic0 != PING_TOPIC
        ) {
            revert UnexpectedLog(log_.chainId, log_.contractAddress, log_.topic0);
        }

        uint256 originTimestamp = abi.decode(log_.data, (uint256));
        bytes memory payload = abi.encodeWithSelector(
            ProbeReceiver.receivePing.selector,
            address(0),
            bytes32(log_.topic1),
            originTimestamp,
            log_.chainId
        );
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: destinationChainId,
                recipient: receiver,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );
    }
}

