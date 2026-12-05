// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { DemoToken } from "../src/chain/DemoToken.sol";
import { FlynchQuota } from "../src/chain/FlynchQuota.sol";
import { FlynchQuoteBook } from "../src/chain/FlynchQuoteBook.sol";
import { FlynchTypes } from "../src/shared/FlynchTypes.sol";

contract FlynchQuoteBookTest is Test {
    uint256 internal constant MAKER_KEY = 0xA11CE;
    address internal maker;
    address internal taker = makeAddr("taker");
    address internal control = makeAddr("control");

    DemoToken internal kETH;
    DemoToken internal kUSD;
    FlynchQuota internal quota;
    FlynchQuoteBook internal quoteBook;

    function setUp() external {
        maker = vm.addr(MAKER_KEY);
        kETH = new DemoToken("Demo Ether", "kETH");
        kUSD = new DemoToken("Demo Dollar", "kUSD");
        quota = new FlynchQuota(address(this));
        quoteBook = new FlynchQuoteBook(quota, 5 seconds);
        quota.setQuoteBook(address(quoteBook));
        quota.setControl(control);

        vm.prank(maker);
        quoteBook.registerMaker(new address[](0));

        vm.prank(maker);
        kETH.faucet();
        vm.prank(taker);
        kUSD.faucet();
        vm.prank(maker);
        kETH.approve(address(quoteBook), type(uint256).max);
        vm.prank(taker);
        kUSD.approve(address(quoteBook), type(uint256).max);
    }

    function testLocalCapRejectsFillWithoutReactive() external {
        quota.configureLocalAllocation(maker, 60_000 ether);
        FlynchTypes.Quote memory quote = _quote(61 ether, 1_000 ether, 1);
        bytes memory signature = _sign(quote);

        vm.expectRevert(
            abi.encodeWithSelector(
                FlynchQuota.AllocationExceeded.selector, 61_000 ether, 60_000 ether
            )
        );
        vm.prank(taker);
        quoteBook.fill(quote, signature, quote.sizeBase);

        assertEq(kETH.balanceOf(maker), kETH.FAUCET_AMOUNT());
        assertEq(kUSD.balanceOf(taker), kUSD.FAUCET_AMOUNT());
        assertFalse(quoteBook.nonceUsed(maker, quote.nonce));
    }

    function testSignedFillEscrowsAndFinalizes() external {
        quota.configureLocalAllocation(maker, 60_000 ether);
        FlynchTypes.Quote memory quote = _quote(10 ether, 1_000 ether, 2);
        bytes memory signature = _sign(quote);

        vm.prank(taker);
        bytes32 fillId = quoteBook.fill(quote, signature, quote.sizeBase);

        assertEq(kETH.balanceOf(address(quoteBook)), 10 ether);
        assertEq(kUSD.balanceOf(address(quoteBook)), 10_000 ether);
        assertEq(quota.riskOf(maker).used, 10_000 ether);

        vm.expectPartialRevert(FlynchQuoteBook.EscrowStillActive.selector);
        quoteBook.finalize(fillId);

        vm.warp(block.timestamp + 5 seconds);
        quoteBook.finalize(fillId);
        assertEq(kETH.balanceOf(taker), 10 ether);
        assertEq(kUSD.balanceOf(maker), 10_000 ether);
    }

    function testRejectsSignatureFromDifferentKey() external {
        quota.configureLocalAllocation(maker, 60_000 ether);
        FlynchTypes.Quote memory quote = _quote(1 ether, 1_000 ether, 3);
        bytes32 digest = quoteBook.quoteDigest(quote);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xB0B, digest);

        vm.expectPartialRevert(FlynchQuoteBook.InvalidSignature.selector);
        vm.prank(taker);
        quoteBook.fill(quote, abi.encodePacked(r, s, v), quote.sizeBase);
    }

    function testReservationBlocksCapacityAndCancelReleasesIt() external {
        quota.configureLocalAllocation(maker, 20_000 ether);
        vm.prank(maker);
        quoteBook.reserveQuote(10, 12_000 ether);
        assertEq(quota.riskOf(maker).reserved, 12_000 ether);
        assertEq(quota.available(maker), 8_000 ether);

        vm.prank(maker);
        quoteBook.cancelQuote(10);
        assertEq(quota.riskOf(maker).reserved, 0);
        assertEq(quota.available(maker), 20_000 ether);
    }

    function testReservedQuoteConvertsToExposureAndReleasesRemainder() external {
        quota.configureLocalAllocation(maker, 20_000 ether);
        vm.prank(maker);
        quoteBook.reserveQuote(11, 10_000 ether);
        FlynchTypes.Quote memory quote = _quote(5 ether, 1_000 ether, 11);
        bytes memory signature = _sign(quote);

        vm.prank(taker);
        quoteBook.fill(quote, signature, quote.sizeBase);

        assertEq(quota.riskOf(maker).used, 5_000 ether);
        assertEq(quota.riskOf(maker).reserved, 0);
    }

    function testPostTriggerFillCanBeVoidedAndRefunded() external {
        quota.configureLocalAllocation(maker, 20_000 ether);
        uint256 triggerTime = block.timestamp;
        vm.warp(block.timestamp + 1);
        FlynchTypes.Quote memory quote = _quote(10 ether, 1_000 ether, 12);
        bytes memory signature = _sign(quote);
        uint256 makerBaseBefore = kETH.balanceOf(maker);
        uint256 takerQuoteBefore = kUSD.balanceOf(taker);

        vm.prank(taker);
        bytes32 fillId = quoteBook.fill(quote, signature, quote.sizeBase);

        vm.prank(control);
        quota.setState(
            maker,
            FlynchTypes.MakerState.Restricted,
            uint64(block.timestamp + 30 seconds),
            1,
            5_000 ether,
            triggerTime
        );
        quoteBook.voidFill(fillId);

        assertEq(kETH.balanceOf(maker), makerBaseBefore);
        assertEq(kUSD.balanceOf(taker), takerQuoteBefore);
        assertEq(quota.riskOf(maker).used, 0);
        (,,,,,,,,, bool voided) = quoteBook.fills(fillId);
        assertTrue(voided);
    }

    function _quote(uint256 sizeBase_, uint256 price_, uint256 nonce_)
        internal
        view
        returns (FlynchTypes.Quote memory)
    {
        return FlynchTypes.Quote({
            maker: maker,
            baseToken: address(kETH),
            quoteToken: address(kUSD),
            makerSellsBase: true,
            price: price_,
            sizeBase: sizeBase_,
            expiry: uint64(block.timestamp + 1 hours),
            nonce: nonce_
        });
    }

    function _sign(FlynchTypes.Quote memory quote_) internal view returns (bytes memory) {
        bytes32 digest = quoteBook.quoteDigest(quote_);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(MAKER_KEY, digest);
        return abi.encodePacked(r, s, v);
    }
}

