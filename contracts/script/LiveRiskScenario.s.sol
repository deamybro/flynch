// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script } from "forge-std/Script.sol";
import { console2 } from "forge-std/console2.sol";
import { DemoToken } from "../src/chain/DemoToken.sol";
import { FlynchQuoteBook } from "../src/chain/FlynchQuoteBook.sol";
import { FlynchTypes } from "../src/shared/FlynchTypes.sol";

/// @notice Emits one Base fill above the global Desk limit. The Reactive
/// callback should restrict this maker on both destination chains.
contract LiveRiskScenario is Script {
    function run() external {
        require(block.chainid == 84_532, "run on Base Sepolia");

        uint256 privateKey = vm.envUint("BASE_SEPOLIA_PRIVATE_KEY");
        address maker = vm.addr(privateKey);
        DemoToken kEth = DemoToken(vm.envAddress("BASE_KETH_ADDRESS"));
        DemoToken kUsd = DemoToken(vm.envAddress("BASE_KUSD_ADDRESS"));
        FlynchQuoteBook quoteBook =
            FlynchQuoteBook(vm.envAddress("BASE_QUOTE_BOOK_ADDRESS"));

        uint256 sizeBase = 55 ether;
        uint256 price = 1_000 ether;

        vm.startBroadcast(privateKey);
        if (kEth.balanceOf(maker) < sizeBase) kEth.faucet();
        if (kUsd.balanceOf(maker) < sizeBase * price / 1 ether) kUsd.faucet();
        kEth.approve(address(quoteBook), type(uint256).max);
        kUsd.approve(address(quoteBook), type(uint256).max);

        FlynchTypes.Quote memory quote = FlynchTypes.Quote({
            maker: maker,
            baseToken: address(kEth),
            quoteToken: address(kUsd),
            makerSellsBase: true,
            price: price,
            sizeBase: sizeBase,
            expiry: uint64(block.timestamp + 1 days),
            nonce: block.timestamp
        });
        bytes32 digest = quoteBook.quoteDigest(quote);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, digest);
        bytes32 fillId =
            quoteBook.fill(quote, abi.encodePacked(r, s, v), sizeBase);
        vm.stopBroadcast();

        console2.log("MAKER", maker);
        console2.logBytes32(fillId);
        console2.log("NOTIONAL", sizeBase * price / 1 ether);
    }
}
