// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script } from "forge-std/Script.sol";
import { FlynchControl } from "../src/chain/FlynchControl.sol";

contract ConfigureDestination is Script {
    function run() external {
        bool isBase = block.chainid == 84_532;
        require(isBase || block.chainid == 1_301, "unsupported chain");
        uint256 privateKey = vm.envUint(
            isBase ? "BASE_SEPOLIA_PRIVATE_KEY" : "UNICHAIN_SEPOLIA_PRIVATE_KEY"
        );
        address control = vm.envAddress(
            isBase ? "BASE_CONTROL_ADDRESS" : "UNICHAIN_CONTROL_ADDRESS"
        );
        vm.startBroadcast(privateKey);
        FlynchControl(payable(control)).setWatchdog(
            vm.envAddress("FLYNCH_WATCHDOG_ADDRESS")
        );
        vm.stopBroadcast();
    }
}
