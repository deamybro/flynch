// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { AbstractCallback } from "reactive-lib/base/AbstractCallback.sol";
import { IPayable } from "reactive-lib/interfaces/IPayable.sol";
import { FlynchTypes } from "../shared/FlynchTypes.sol";
import { FlynchQuota } from "./FlynchQuota.sol";
import { FlynchMarket } from "./FlynchMarket.sol";

contract FlynchControl is AbstractCallback {
    FlynchQuota public immutable quota;
    address public immutable admin;
    FlynchMarket public market;
    address public watchdog;
    mapping(address maker => uint64 sequence) public lastSequence;
    mapping(bytes32 commandId => bool) public processed;
    mapping(bytes32 domain => uint64 sequence) public lastDomainSequence;

    event Ack(bytes32 indexed commandId, uint256 indexed chainId, bool applied);
    event MarketSet(address indexed market);
    event WatchdogSet(address indexed watchdog);

    error UnauthorizedAdmin(address caller);
    error InvalidWatchdogSender(address sender);

    constructor(IPayable callbackProxy_, address reactiveSender_, FlynchQuota quota_)
        AbstractCallback(callbackProxy_, reactiveSender_)
    {
        quota = quota_;
        admin = msg.sender;
    }

    function setMarket(FlynchMarket market_) external {
        if (msg.sender != admin || address(market) != address(0)) {
            revert UnauthorizedAdmin(msg.sender);
        }
        market = market_;
        emit MarketSet(address(market_));
    }

    function setWatchdog(address watchdog_) external {
        if (msg.sender != admin || watchdog != address(0)) revert UnauthorizedAdmin(msg.sender);
        watchdog = watchdog_;
        emit WatchdogSet(watchdog_);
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

    function revokeBudget(
        address rvmId_,
        bytes32 commandId_,
        address maker_,
        uint256 amount_,
        uint64 epoch_,
        uint64 sequence_
    ) external onlyServiceProvider onlyCallbackSender(rvmId_) {
        if (!_accept(commandId_, keccak256(abi.encode("REVOKE", maker_)), sequence_)) return;
        quota.revokeBudget(maker_, amount_, epoch_);
        emit Ack(commandId_, block.chainid, true);
    }

    function retrySetState(
        address rvmId_,
        bytes32 commandId_,
        address maker_,
        FlynchTypes.MakerState state_,
        uint64 expiry_,
        uint64 epoch_,
        uint64 sequence_,
        uint256 restrictedMaxFill_,
        uint256 triggerTime_
    ) external onlyServiceProvider {
        if (rvmId_ != watchdog) revert InvalidWatchdogSender(rvmId_);
        if (processed[commandId_] || sequence_ <= lastSequence[maker_]) {
            emit Ack(commandId_, block.chainid, false);
            return;
        }
        processed[commandId_] = true;
        lastSequence[maker_] = sequence_;
        quota.setState(maker_, state_, expiry_, epoch_, restrictedMaxFill_, triggerTime_);
        emit Ack(commandId_, block.chainid, true);
    }

    function grantBudget(
        address rvmId_,
        bytes32 commandId_,
        address maker_,
        uint256 amount_,
        uint64 epoch_,
        uint64 sequence_
    ) external onlyServiceProvider onlyCallbackSender(rvmId_) {
        if (!_accept(commandId_, keccak256(abi.encode("GRANT", maker_)), sequence_)) return;
        quota.grantBudget(maker_, amount_, epoch_);
        emit Ack(commandId_, block.chainid, true);
    }

    function closeMarket(
        address rvmId_,
        bytes32 commandId_,
        bytes32 marketId_,
        bool outcome_,
        uint64 eventTime_,
        uint64 sequence_
    ) external onlyServiceProvider onlyCallbackSender(rvmId_) {
        if (!_accept(commandId_, keccak256(abi.encode("MARKET", marketId_)), sequence_)) return;
        market.close(marketId_, outcome_, eventTime_);
        emit Ack(commandId_, block.chainid, true);
    }

    function _accept(bytes32 commandId_, bytes32 domain_, uint64 sequence_)
        internal
        returns (bool)
    {
        if (processed[commandId_] || sequence_ <= lastDomainSequence[domain_]) {
            emit Ack(commandId_, block.chainid, false);
            return false;
        }
        processed[commandId_] = true;
        lastDomainSequence[domain_] = sequence_;
        return true;
    }
}

