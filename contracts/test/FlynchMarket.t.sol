// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { DemoToken } from "../src/chain/DemoToken.sol";
import { FlynchMarket } from "../src/chain/FlynchMarket.sol";

contract FlynchMarketTest is Test {
    DemoToken internal kUsd;
    FlynchMarket internal market;
    address internal control = makeAddr("control");
    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");
    address internal late = makeAddr("late");

    function setUp() external {
        kUsd = new DemoToken("Demo Dollar", "kUSD");
        market = new FlynchMarket(kUsd, address(this));
        market.setControl(control);
        _fund(alice);
        _fund(bob);
        _fund(late);
    }

    function testLateBetIsRefundedAndWinningBetReceivesPool() external {
        vm.warp(100);
        bytes32 marketId = _create(200, bytes32("event"));
        vm.prank(alice);
        market.bet(marketId, true, 100 ether);
        vm.warp(101);
        vm.prank(bob);
        market.bet(marketId, false, 100 ether);
        vm.warp(103);
        vm.prank(late);
        market.bet(marketId, true, 50 ether);

        vm.prank(control);
        market.close(marketId, true, 102);

        uint256 aliceBefore = kUsd.balanceOf(alice);
        vm.prank(alice);
        assertEq(market.claim(marketId), 200 ether);
        assertEq(kUsd.balanceOf(alice), aliceBefore + 200 ether);

        uint256 lateBefore = kUsd.balanceOf(late);
        vm.prank(late);
        assertEq(market.claim(marketId), 50 ether);
        assertEq(kUsd.balanceOf(late), lateBefore + 50 ether);

        vm.expectPartialRevert(FlynchMarket.NothingToClaim.selector);
        vm.prank(bob);
        market.claim(marketId);
    }

    function testNoEventDeadlineSettlesNo() external {
        vm.warp(1_000);
        bytes32 marketId = _create(1_010, bytes32("deadline"));
        vm.prank(alice);
        market.bet(marketId, true, 100 ether);
        vm.prank(bob);
        market.bet(marketId, false, 100 ether);
        vm.warp(1_011);
        market.settleNoAfterDeadline(marketId);

        vm.prank(bob);
        assertEq(market.claim(marketId), 200 ether);
    }

    function _create(uint64 deadline_, bytes32 salt_) internal returns (bytes32) {
        return market.createMarket(
            1_301,
            address(0x1234),
            uint256(keccak256("Decision(bytes32,bool,uint256)")),
            abi.encode(true),
            deadline_,
            salt_
        );
    }

    function _fund(address account_) internal {
        vm.prank(account_);
        kUsd.faucet();
        vm.prank(account_);
        kUsd.approve(address(market), type(uint256).max);
    }
}
