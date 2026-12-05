// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script } from "forge-std/Script.sol";
import { console2 } from "forge-std/console2.sol";
import { IPayable } from "reactive-lib/interfaces/IPayable.sol";
import { DemoToken } from "../src/chain/DemoToken.sol";
import { FlynchQuota } from "../src/chain/FlynchQuota.sol";
import { FlynchQuoteBook } from "../src/chain/FlynchQuoteBook.sol";
import { FlynchMarket } from "../src/chain/FlynchMarket.sol";
import { FlynchControl } from "../src/chain/FlynchControl.sol";
import { FlynchReferencePool } from "../src/chain/FlynchReferencePool.sol";

contract DeployChainStack is Script {
    address internal constant BASE_PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;
    address internal constant UNICHAIN_PROXY = 0x775c9B990ADe401060B78D0e98684eEf8d2466C1;

    function run() external {
        bool isBase = block.chainid == 84_532;
        require(isBase || block.chainid == 1_301, "unsupported chain");
        uint256 privateKey = vm.envUint(
            isBase ? "BASE_SEPOLIA_PRIVATE_KEY" : "UNICHAIN_SEPOLIA_PRIVATE_KEY"
        );
        address owner = vm.addr(privateKey);
        address desk = vm.envAddress("FLYNCH_DESK_ADDRESS");
        address proxy = isBase ? BASE_PROXY : UNICHAIN_PROXY;

        vm.startBroadcast(privateKey);
        DemoToken kEth = new DemoToken("FLYNCH Demo Ether", "kETH");
        DemoToken kUsd = new DemoToken("FLYNCH Demo Dollar", "kUSD");
        FlynchQuota quota = new FlynchQuota(owner);
        FlynchQuoteBook quoteBook = new FlynchQuoteBook(quota, 5 seconds);
        FlynchMarket market = new FlynchMarket(kUsd, owner);
        FlynchControl control =
            new FlynchControl(IPayable(payable(proxy)), desk, quota);
        FlynchReferencePool referencePool =
            new FlynchReferencePool(owner, 1_000 ether);
        quota.setQuoteBook(address(quoteBook));
        quota.setControl(address(control));
        market.setControl(address(control));
        control.setMarket(market);
        quota.configureLocalAllocation(owner, isBase ? 60_000 ether : 40_000 ether);
        address[] memory wallets = new address[](1);
        wallets[0] = owner;
        quoteBook.registerMaker(wallets);
        vm.stopBroadcast();

        console2.log("KETH", address(kEth));
        console2.log("KUSD", address(kUsd));
        console2.log("QUOTA", address(quota));
        console2.log("QUOTE_BOOK", address(quoteBook));
        console2.log("MARKET", address(market));
        console2.log("CONTROL", address(control));
        console2.log("REFERENCE_POOL", address(referencePool));
    }
}
