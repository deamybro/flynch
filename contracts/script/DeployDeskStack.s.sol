// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script } from "forge-std/Script.sol";
import { console2 } from "forge-std/console2.sol";
import { FlynchDesk } from "../src/reactive/FlynchDesk.sol";
import { FlynchWatchdog } from "../src/reactive/FlynchWatchdog.sol";

contract DeployDeskStack is Script {
    function run() external {
        uint256 privateKey = vm.envUint("LASNA_PRIVATE_KEY");
        address owner = vm.addr(privateKey);
        address expectedDesk = vm.envAddress("FLYNCH_DESK_ADDRESS");

        vm.startBroadcast(privateKey);
        FlynchDesk desk = new FlynchDesk(
            owner,
            vm.envAddress("BASE_QUOTE_BOOK_ADDRESS"),
            vm.envAddress("BASE_CONTROL_ADDRESS"),
            vm.envAddress("UNICHAIN_QUOTE_BOOK_ADDRESS"),
            vm.envAddress("UNICHAIN_CONTROL_ADDRESS")
        );
        require(address(desk) == expectedDesk, "desk address mismatch");
        desk.configureP1(
            vm.envAddress("BASE_MARKET_ADDRESS"),
            vm.envAddress("UNICHAIN_MARKET_ADDRESS"),
            vm.envAddress("BASE_REFERENCE_POOL_ADDRESS"),
            vm.envAddress("UNICHAIN_REFERENCE_POOL_ADDRESS"),
            500
        );
        desk.configureMaker(owner, 50_000 ether, 80_000 ether, 3, 5_000 ether);
        FlynchWatchdog watchdog = new FlynchWatchdog(
            address(desk),
            vm.envAddress("BASE_CONTROL_ADDRESS"),
            vm.envAddress("UNICHAIN_CONTROL_ADDRESS")
        );
        vm.stopBroadcast();

        console2.log("FLYNCH_DESK", address(desk));
        console2.log("FLYNCH_WATCHDOG", address(watchdog));
    }
}
