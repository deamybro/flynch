// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script } from "forge-std/Script.sol";
import { console2 } from "forge-std/console2.sol";
import { IPayable } from "reactive-lib/interfaces/IPayable.sol";
import { ProbeReceiver } from "../src/chain/ProbeReceiver.sol";

contract DeployProbeReceiver is Script {
    address internal constant UNICHAIN_CALLBACK_PROXY = 0x775c9B990ADe401060B78D0e98684eEf8d2466C1;

    function run() external returns (ProbeReceiver receiver) {
        uint256 privateKey = vm.envUint("UNICHAIN_SEPOLIA_PRIVATE_KEY");
        address predictedReactive = vm.envAddress("PROBE_REACTIVE_ADDRESS");
        vm.startBroadcast(privateKey);
        receiver = new ProbeReceiver(IPayable(payable(UNICHAIN_CALLBACK_PROXY)), predictedReactive);
        vm.stopBroadcast();
        console2.log("PROBE_RECEIVER_ADDRESS", address(receiver));
    }
}

