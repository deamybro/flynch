// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script } from "forge-std/Script.sol";
import { console2 } from "forge-std/console2.sol";
import { ProbeEmitter } from "../src/chain/ProbeEmitter.sol";

contract DeployProbeEmitter is Script {
    function run() external returns (ProbeEmitter emitter) {
        uint256 privateKey = vm.envUint("BASE_SEPOLIA_PRIVATE_KEY");
        vm.startBroadcast(privateKey);
        emitter = new ProbeEmitter();
        vm.stopBroadcast();
        console2.log("PROBE_EMITTER_ADDRESS", address(emitter));
    }
}

