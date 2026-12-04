// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script } from "forge-std/Script.sol";
import { console2 } from "forge-std/console2.sol";
import { ProbeEmitter } from "../src/chain/ProbeEmitter.sol";

contract SendProbe is Script {
    function run() external returns (bytes32 pingId) {
        uint256 privateKey = vm.envUint("BASE_SEPOLIA_PRIVATE_KEY");
        ProbeEmitter emitter = ProbeEmitter(vm.envAddress("PROBE_EMITTER_ADDRESS"));
        pingId = vm.envBytes32("PROBE_PING_ID");
        vm.startBroadcast(privateKey);
        emitter.ping(pingId);
        vm.stopBroadcast();
        console2.logBytes32(pingId);
    }
}

