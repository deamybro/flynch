// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { FlynchQuota } from "../src/chain/FlynchQuota.sol";
import { FlynchTypes } from "../src/shared/FlynchTypes.sol";

contract FlynchQuotaTest is Test {
    address internal maker = makeAddr("maker");
    address internal quoteBook = makeAddr("quoteBook");
    address internal control = makeAddr("control");
    FlynchQuota internal quota;

    function setUp() external {
        quota = new FlynchQuota(address(this));
        quota.setQuoteBook(quoteBook);
        quota.setControl(control);
        quota.configureLocalAllocation(maker, 100_000 ether);
    }

    function testRestrictedStateCapsPerFill() external {
        _setState(FlynchTypes.MakerState.Restricted, 10_000 ether, 1);

        vm.expectRevert(
            abi.encodeWithSelector(
                FlynchQuota.RestrictedFillTooLarge.selector, 10_001 ether, 10_000 ether
            )
        );
        vm.prank(quoteBook);
        quota.authorize(maker, 10_001 ether, 1 ether);

        vm.prank(quoteBook);
        quota.authorize(maker, 10_000 ether, 1 ether);
    }

    function testReduceOnlyAcceptsOnlySmallerAbsolutePosition() external {
        vm.prank(quoteBook);
        quota.authorize(maker, 10_000 ether, 10 ether);
        _setState(FlynchTypes.MakerState.ReduceOnly, 0, 1);

        vm.expectPartialRevert(FlynchQuota.PositionNotReduced.selector);
        vm.prank(quoteBook);
        quota.authorize(maker, 1_000 ether, 1 ether);

        vm.prank(quoteBook);
        quota.authorize(maker, 1_000 ether, -1 ether);
        assertEq(quota.riskOf(maker).netBase, 9 ether);
    }

    function testFrozenStateExpiresLocallyWithoutUnfreeze() external {
        _setState(FlynchTypes.MakerState.Frozen, 0, 7);
        vm.expectRevert(abi.encodeWithSelector(FlynchQuota.MakerFrozen.selector, maker));
        vm.prank(quoteBook);
        quota.authorize(maker, 1_000 ether, 1 ether);

        vm.warp(block.timestamp + 31 seconds);
        vm.prank(quoteBook);
        quota.authorize(maker, 1_000 ether, 1 ether);
        assertEq(uint8(quota.riskOf(maker).state), uint8(FlynchTypes.MakerState.Normal));
    }

    function testRevokeCannotReduceBelowCommittedAndGrantRestoresCapacity() external {
        vm.prank(quoteBook);
        quota.authorize(maker, 40_000 ether, 1 ether);

        vm.expectRevert(
            abi.encodeWithSelector(
                FlynchQuota.RevokeExceedsFreeAllocation.selector, 70_000 ether, 60_000 ether
            )
        );
        vm.prank(control);
        quota.revokeBudget(maker, 70_000 ether, 1);

        vm.prank(control);
        quota.revokeBudget(maker, 60_000 ether, 1);
        assertEq(quota.riskOf(maker).allocated, 40_000 ether);

        vm.prank(control);
        quota.grantBudget(maker, 20_000 ether, 2);
        assertEq(quota.riskOf(maker).allocated, 60_000 ether);
    }

    function _setState(FlynchTypes.MakerState state_, uint256 maxFill_, uint64 epoch_) internal {
        vm.prank(control);
        quota.setState(
            maker, state_, uint64(block.timestamp + 30 seconds), epoch_, maxFill_, block.timestamp
        );
    }
}

