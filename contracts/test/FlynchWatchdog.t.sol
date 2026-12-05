// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { IReactive } from "reactive-lib/interfaces/IReactive.sol";
import { ISystemContract } from "reactive-lib/interfaces/ISystemContract.sol";
import { FlynchTypes } from "../src/shared/FlynchTypes.sol";
import { FlynchWatchdog } from "../src/reactive/FlynchWatchdog.sol";

contract MockWatchdogSystem is ISystemContract {
    CallbackConfiguration_V_1_0[] internal _callbacks;
    receive() external payable { }
    function debt(address) external pure returns (uint256) { return 0; }
    function subscribe(uint256, address, uint256, uint256, uint256, uint256) external { }
    function unsubscribe(uint256, address, uint256, uint256, uint256, uint256) external { }
    function requestCallback(CallbackVersion, bytes memory) external { }
    function requestCallbackV_1_0(CallbackConfiguration_V_1_0 memory config_) external {
        _callbacks.push(config_);
    }
    function callbackCount() external view returns (uint256) { return _callbacks.length; }
    function callbackAt(uint256 index_) external view returns (uint256, address, uint64) {
        CallbackConfiguration_V_1_0 storage item = _callbacks[index_];
        return (item.chainId, item.recipient, item.gasLimit);
    }
}

contract FlynchWatchdogTest is Test {
    address internal constant SYSTEM = 0x8888888888888888888888888888888888888888;
    address internal desk = makeAddr("desk");
    address internal baseControl = makeAddr("baseControl");
    address internal uniControl = makeAddr("uniControl");
    address internal maker = makeAddr("maker");
    FlynchWatchdog internal watchdog;

    function setUp() external {
        MockWatchdogSystem implementation = new MockWatchdogSystem();
        vm.etch(SYSTEM, address(implementation).code);
        watchdog = new FlynchWatchdog(desk, baseControl, uniControl);
    }

    function testRetriesOnlyMissingAcknowledgementsWithGasStepping() external {
        vm.warp(100);
        bytes32 commandId = keccak256("command");
        IReactive.LogRecord memory queued = _queued(commandId);
        vm.prank(SYSTEM);
        watchdog.react(queued);

        vm.warp(111);
        IReactive.LogRecord memory cron = _cron();
        vm.prank(SYSTEM);
        watchdog.react(cron);
        assertEq(MockWatchdogSystem(payable(SYSTEM)).callbackCount(), 2);
        (uint256 chain0,, uint64 gas0) = MockWatchdogSystem(payable(SYSTEM)).callbackAt(0);
        (uint256 chain1,, uint64 gas1) = MockWatchdogSystem(payable(SYSTEM)).callbackAt(1);
        assertEq(chain0, 84_532);
        assertEq(chain1, 1_301);
        assertEq(gas0, 650_000);
        assertEq(gas1, 650_000);

        IReactive.LogRecord memory ack = _ack(commandId, 84_532, baseControl);
        vm.prank(SYSTEM);
        watchdog.react(ack);
        vm.warp(122);
        cron = _cron();
        vm.prank(SYSTEM);
        watchdog.react(cron);
        assertEq(MockWatchdogSystem(payable(SYSTEM)).callbackCount(), 3);
        (uint256 lastChain,, uint64 lastGas) =
            MockWatchdogSystem(payable(SYSTEM)).callbackAt(2);
        assertEq(lastChain, 1_301);
        assertEq(lastGas, 800_000);
    }

    function _queued(bytes32 commandId_) internal view returns (IReactive.LogRecord memory) {
        return IReactive.LogRecord({
            chainId: block.chainid,
            contractAddress: desk,
            topic0: watchdog.COMMAND_TOPIC(),
            topic1: uint256(commandId_),
            topic2: uint256(uint160(maker)),
            topic3: 0,
            data: abi.encode(
                uint64(1),
                FlynchTypes.MakerState.Restricted,
                uint64(200),
                uint64(1),
                uint256(1_000 ether),
                uint256(100)
            ),
            blockNumber: 1,
            opCode: 3,
            blockHash: 2,
            txHash: 3,
            logIndex: 0
        });
    }

    function _ack(bytes32 commandId_, uint256 chainId_, address control_)
        internal
        view
        returns (IReactive.LogRecord memory)
    {
        return IReactive.LogRecord({
            chainId: chainId_,
            contractAddress: control_,
            topic0: watchdog.ACK_TOPIC(),
            topic1: uint256(commandId_),
            topic2: chainId_,
            topic3: 0,
            data: abi.encode(true),
            blockNumber: 1,
            opCode: 3,
            blockHash: 2,
            txHash: 3,
            logIndex: 0
        });
    }

    function _cron() internal view returns (IReactive.LogRecord memory) {
        return IReactive.LogRecord({
            chainId: block.chainid,
            contractAddress: watchdog.CRON_EMITTER(),
            topic0: watchdog.CRON10_TOPIC(),
            topic1: 0,
            topic2: 0,
            topic3: 0,
            data: abi.encode(block.number),
            blockNumber: block.number,
            opCode: 1,
            blockHash: 2,
            txHash: 3,
            logIndex: 0
        });
    }
}
