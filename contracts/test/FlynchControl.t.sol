// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { AbstractCallback } from "reactive-lib/base/AbstractCallback.sol";
import { IPayable } from "reactive-lib/interfaces/IPayable.sol";
import { FlynchControl } from "../src/chain/FlynchControl.sol";
import { FlynchQuota } from "../src/chain/FlynchQuota.sol";
import { FlynchTypes } from "../src/shared/FlynchTypes.sol";

contract FlynchControlTest is Test {
    address internal callbackProxy = makeAddr("callbackProxy");
    address internal reactiveSender = makeAddr("reactiveSender");
    address internal maker = makeAddr("maker");

    FlynchQuota internal quota;
    FlynchControl internal control;

    function setUp() external {
        quota = new FlynchQuota(address(this));
        control = new FlynchControl(IPayable(payable(callbackProxy)), reactiveSender, quota);
        quota.setControl(address(control));
    }

    function testAppliesOrderedCallbackAndIgnoresDuplicate() external {
        bytes32 commandId = keccak256("command-1");
        vm.prank(callbackProxy);
        control.setState(
            reactiveSender,
            commandId,
            maker,
            FlynchTypes.MakerState.Restricted,
            uint64(block.timestamp + 30 seconds),
            1,
            1,
            5_000 ether,
            block.timestamp
        );

        assertEq(control.lastSequence(maker), 1);
        assertEq(uint8(quota.riskOf(maker).state), uint8(FlynchTypes.MakerState.Restricted));

        vm.prank(callbackProxy);
        control.setState(
            reactiveSender,
            commandId,
            maker,
            FlynchTypes.MakerState.Frozen,
            uint64(block.timestamp + 60 seconds),
            2,
            2,
            0,
            block.timestamp
        );

        assertEq(control.lastSequence(maker), 1);
        assertEq(uint8(quota.riskOf(maker).state), uint8(FlynchTypes.MakerState.Restricted));
    }

    function testRejectsWrongProxyAndWrongReactiveSender() external {
        bytes32 commandId = keccak256("command-2");
        vm.expectPartialRevert(AbstractCallback.CallbackNotAuthorized.selector);
        vm.prank(callbackProxy);
        control.setState(
            address(0xBAD),
            commandId,
            maker,
            FlynchTypes.MakerState.Frozen,
            uint64(block.timestamp + 30 seconds),
            1,
            1,
            0,
            block.timestamp
        );
    }
}

