// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { AbstractCallback } from "reactive-lib/base/AbstractCallback.sol";
import { IPayable } from "reactive-lib/interfaces/IPayable.sol";

contract ProbeReceiver is AbstractCallback {
    bytes32 public lastPingId;
    uint256 public lastOriginTimestamp;
    uint256 public lastOriginChainId;
    uint256 public callbackTimestamp;

    event PingReceived(
        bytes32 indexed pingId,
        uint256 indexed originChainId,
        uint256 originTimestamp,
        uint256 callbackTimestamp
    );

    constructor(IPayable callbackProxy_, address reactiveSender_)
        AbstractCallback(callbackProxy_, reactiveSender_)
    { }

    function receivePing(
        address rvmId_,
        bytes32 pingId_,
        uint256 originTimestamp_,
        uint256 originChainId_
    ) external onlyServiceProvider onlyCallbackSender(rvmId_) {
        lastPingId = pingId_;
        lastOriginTimestamp = originTimestamp_;
        lastOriginChainId = originChainId_;
        callbackTimestamp = block.timestamp;
        emit PingReceived(pingId_, originChainId_, originTimestamp_, block.timestamp);
    }
}

