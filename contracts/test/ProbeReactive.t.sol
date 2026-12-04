// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { IReactive } from "reactive-lib/interfaces/IReactive.sol";
import { ISystemContract } from "reactive-lib/interfaces/ISystemContract.sol";
import { IPayable } from "reactive-lib/interfaces/IPayable.sol";
import { ProbeEmitter } from "../src/chain/ProbeEmitter.sol";
import { ProbeReceiver } from "../src/chain/ProbeReceiver.sol";
import { ProbeReactive } from "../src/reactive/ProbeReactive.sol";

contract MockSystem is ISystemContract {
    uint256 public subscribedChainId;
    address public subscribedContract;
    uint256 public subscribedTopic0;
    uint256 public callbackChainId;
    address public callbackRecipient;
    uint64 public callbackGasLimit;
    bytes public callbackPayload;

    receive() external payable { }

    function debt(address) external pure returns (uint256) {
        return 0;
    }

    function subscribe(
        uint256 chainId_,
        address contract_,
        uint256 topic0_,
        uint256,
        uint256,
        uint256
    ) external {
        subscribedChainId = chainId_;
        subscribedContract = contract_;
        subscribedTopic0 = topic0_;
    }

    function unsubscribe(uint256, address, uint256, uint256, uint256, uint256) external { }

    function requestCallback(CallbackVersion, bytes memory) external { }

    function requestCallbackV_1_0(CallbackConfiguration_V_1_0 memory config_) external {
        callbackChainId = config_.chainId;
        callbackRecipient = config_.recipient;
        callbackGasLimit = config_.gasLimit;
        callbackPayload = config_.payload;
    }
}

contract ProbeReactiveTest is Test {
    address internal constant SYSTEM = 0x8888888888888888888888888888888888888888;
    uint256 internal constant BASE_SEPOLIA = 84_532;
    uint256 internal constant UNICHAIN_SEPOLIA = 1_301;

    address internal callbackProxy = makeAddr("callbackProxy");
    ProbeEmitter internal emitter;
    ProbeReceiver internal receiver;
    ProbeReactive internal reactive;

    function setUp() external {
        MockSystem implementation = new MockSystem();
        vm.etch(SYSTEM, address(implementation).code);
        emitter = new ProbeEmitter();

        address predictedReactive =
            vm.computeCreateAddress(address(this), vm.getNonce(address(this)) + 1);
        receiver = new ProbeReceiver(IPayable(payable(callbackProxy)), predictedReactive);
        reactive = new ProbeReactive(
            BASE_SEPOLIA, address(emitter), UNICHAIN_SEPOLIA, address(receiver)
        );
        assertEq(address(reactive), predictedReactive);
    }

    function testSubscribesAndRequestsAuthenticatedOmniCallback() external {
        MockSystem system = MockSystem(payable(SYSTEM));
        assertEq(system.subscribedChainId(), BASE_SEPOLIA);
        assertEq(system.subscribedContract(), address(emitter));
        assertEq(system.subscribedTopic0(), reactive.PING_TOPIC());

        bytes32 pingId = keccak256("phase-0-probe");
        uint256 originTimestamp = 1_800_000_000;
        IReactive.LogRecord memory record = IReactive.LogRecord({
            chainId: BASE_SEPOLIA,
            contractAddress: address(emitter),
            topic0: reactive.PING_TOPIC(),
            topic1: uint256(pingId),
            topic2: 0,
            topic3: 0,
            data: abi.encode(originTimestamp),
            blockNumber: 100,
            opCode: 0,
            blockHash: 1,
            txHash: 2,
            logIndex: 0
        });

        vm.prank(SYSTEM);
        reactive.react(record);

        assertEq(system.callbackChainId(), UNICHAIN_SEPOLIA);
        assertEq(system.callbackRecipient(), address(receiver));
        assertEq(system.callbackGasLimit(), 200_000);

        // Reactive Network overwrites the first address placeholder with the reactive sender.
        bytes memory deliveredPayload = abi.encodeWithSelector(
            ProbeReceiver.receivePing.selector,
            address(reactive),
            pingId,
            originTimestamp,
            BASE_SEPOLIA
        );
        vm.warp(originTimestamp + 2 seconds);
        vm.prank(callbackProxy);
        (bool success,) = address(receiver).call(deliveredPayload);
        assertTrue(success);
        assertEq(receiver.lastPingId(), pingId);
        assertEq(receiver.lastOriginTimestamp(), originTimestamp);
        assertEq(receiver.lastOriginChainId(), BASE_SEPOLIA);
        assertEq(receiver.callbackTimestamp(), originTimestamp + 2 seconds);
    }

    function testRejectsUnexpectedLog() external {
        IReactive.LogRecord memory record = IReactive.LogRecord({
            chainId: UNICHAIN_SEPOLIA,
            contractAddress: address(emitter),
            topic0: reactive.PING_TOPIC(),
            topic1: 0,
            topic2: 0,
            topic3: 0,
            data: abi.encode(block.timestamp),
            blockNumber: 0,
            opCode: 0,
            blockHash: 0,
            txHash: 0,
            logIndex: 0
        });

        vm.expectPartialRevert(ProbeReactive.UnexpectedLog.selector);
        vm.prank(SYSTEM);
        reactive.react(record);
    }
}

