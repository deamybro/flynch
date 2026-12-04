// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script } from "forge-std/Script.sol";
import { console2 } from "forge-std/console2.sol";
import { ProbeReactive } from "../src/reactive/ProbeReactive.sol";

contract DeployProbeReactive is Script {
    uint256 internal constant BASE_SEPOLIA = 84_532;
    uint256 internal constant UNICHAIN_SEPOLIA = 1_301;

    function run() external returns (ProbeReactive reactive) {
        uint256 privateKey = vm.envUint("LASNA_PRIVATE_KEY");
        address emitter = vm.envAddress("PROBE_EMITTER_ADDRESS");
        address receiver = vm.envAddress("PROBE_RECEIVER_ADDRESS");
        address expectedReactive = vm.envAddress("PROBE_REACTIVE_ADDRESS");
        vm.startBroadcast(privateKey);
        reactive = new ProbeReactive(BASE_SEPOLIA, emitter, UNICHAIN_SEPOLIA, receiver);
        vm.stopBroadcast();
        require(address(reactive) == expectedReactive, "unexpected reactive address");
        console2.log("PROBE_REACTIVE_ADDRESS", address(reactive));
    }
}

