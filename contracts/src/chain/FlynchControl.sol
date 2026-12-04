// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { AbstractCallback } from "reactive-lib/base/AbstractCallback.sol";
import { IPayable } from "reactive-lib/interfaces/IPayable.sol";
import { FlynchTypes } from "../shared/FlynchTypes.sol";
import { FlynchQuota } from "./FlynchQuota.sol";

contract FlynchControl is AbstractCallback {
    FlynchQuota public immutable quota;
    mapping(address maker => uint64 sequence) public lastSequence;
    mapping(bytes32 commandId => bool) public processed;

    event Ack(bytes32 indexed commandId, uint256 indexed chainId, bool applied);

    constructor(IPayable callbackProxy_, address reactiveSender_, FlynchQuota quota_)
        AbstractCallback(callbackProxy_, reactiveSender_)
    {
        quota = quota_;
    }

    function setState(
        address rvmId_,
        bytes32 commandId_,
        address maker_,
        FlynchTypes.MakerState state_,
        uint64 expiry_,
        uint64 epoch_,
        uint64 sequence_,
        uint256 restrictedMaxFill_,
        uint256 triggerTime_
    ) external onlyServiceProvider onlyCallbackSender(rvmId_) {
        if (processed[commandId_] || sequence_ <= lastSequence[maker_]) {
            emit Ack(commandId_, block.chainid, false);
            return;
        }
        processed[commandId_] = true;
        lastSequence[maker_] = sequence_;
        quota.setState(maker_, state_, expiry_, epoch_, restrictedMaxFill_, triggerTime_);
        emit Ack(commandId_, block.chainid, true);
    }
}

