// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";
import { FlynchTypes } from "../shared/FlynchTypes.sol";

contract FlynchQuota is Ownable {
    struct Risk {
        uint256 allocated;
        uint256 used;
        uint256 reserved;
        int256 netBase;
        FlynchTypes.MakerState state;
        uint64 stateExpiry;
        uint64 epoch;
        uint256 restrictedMaxFill;
        uint64 voidAfterTime;
        uint256 voidThreshold;
    }

    address public quoteBook;
    address public control;
    mapping(address maker => Risk) private _risk;

    error UnauthorizedCaller(address caller);
    error AddressAlreadySet();
    error AllocationExceeded(uint256 requested, uint256 available);
    error RestrictedFillTooLarge(uint256 requested, uint256 maximum);
    error MakerFrozen(address maker);
    error PositionNotReduced(int256 beforePosition, int256 afterPosition);
    error StaleEpoch(uint64 received, uint64 current);
    error ReservationExceeded(uint256 requested, uint256 reserved);
    error RevokeExceedsFreeAllocation(uint256 requested, uint256 freeAllocation);

    event QuoteBookSet(address indexed quoteBook);
    event ControlSet(address indexed control);
    event QuotaChanged(address indexed maker, uint256 allocated, uint256 used, uint256 reserved);
    event StateChanged(
        address indexed maker,
        FlynchTypes.MakerState state,
        uint64 expiry,
        uint64 epoch,
        uint256 triggerTime
    );

    constructor(address owner_) Ownable(owner_) { }

    modifier onlyQuoteBook() {
        if (msg.sender != quoteBook) revert UnauthorizedCaller(msg.sender);
        _;
    }

    modifier onlyControl() {
        if (msg.sender != control) revert UnauthorizedCaller(msg.sender);
        _;
    }

    function setQuoteBook(address quoteBook_) external onlyOwner {
        if (quoteBook != address(0)) revert AddressAlreadySet();
        quoteBook = quoteBook_;
        emit QuoteBookSet(quoteBook_);
    }

    function setControl(address control_) external onlyOwner {
        if (control != address(0)) revert AddressAlreadySet();
        control = control_;
        emit ControlSet(control_);
    }

    function configureLocalAllocation(address maker_, uint256 allocation_) external onlyOwner {
        Risk storage risk = _risk[maker_];
        if (risk.used + risk.reserved > allocation_) {
            revert AllocationExceeded(risk.used + risk.reserved, allocation_);
        }
        risk.allocated = allocation_;
        emit QuotaChanged(maker_, risk.allocated, risk.used, risk.reserved);
    }

    function riskOf(address maker_) public view returns (Risk memory risk) {
        risk = _risk[maker_];
        if (risk.state != FlynchTypes.MakerState.Normal && block.timestamp >= risk.stateExpiry) {
            risk.state = FlynchTypes.MakerState.Normal;
            risk.stateExpiry = 0;
            risk.restrictedMaxFill = 0;
        }
    }

    function available(address maker_) external view returns (uint256) {
        Risk memory risk = riskOf(maker_);
        return risk.allocated - risk.used - risk.reserved;
    }

    function reserve(address maker_, uint256 notional_) external onlyQuoteBook {
        _expireState(maker_);
        Risk storage risk = _risk[maker_];
        uint256 free = risk.allocated - risk.used - risk.reserved;
        if (notional_ > free) revert AllocationExceeded(notional_, free);
        risk.reserved += notional_;
        emit QuotaChanged(maker_, risk.allocated, risk.used, risk.reserved);
    }

    function releaseReservation(address maker_, uint256 notional_) external onlyQuoteBook {
        Risk storage risk = _risk[maker_];
        if (notional_ > risk.reserved) {
            revert ReservationExceeded(notional_, risk.reserved);
        }
        risk.reserved -= notional_;
        emit QuotaChanged(maker_, risk.allocated, risk.used, risk.reserved);
    }

    function authorize(address maker_, uint256 notional_, int256 deltaBase_)
        external
        onlyQuoteBook
    {
        _authorize(maker_, notional_, deltaBase_, false);
    }

    function authorizeReserved(address maker_, uint256 notional_, int256 deltaBase_)
        external
        onlyQuoteBook
    {
        _authorize(maker_, notional_, deltaBase_, true);
    }

    function releaseExposure(address maker_, uint256 notional_, int256 deltaBase_)
        external
        onlyQuoteBook
    {
        Risk storage risk = _risk[maker_];
        if (notional_ > risk.used) revert AllocationExceeded(notional_, risk.used);
        risk.used -= notional_;
        risk.netBase -= deltaBase_;
        emit QuotaChanged(maker_, risk.allocated, risk.used, risk.reserved);
    }

    function shouldVoid(address maker_, uint64 fillTime_, uint256 notional_)
        external
        view
        returns (bool)
    {
        Risk memory risk = _risk[maker_];
        return risk.voidAfterTime != 0 && fillTime_ > risk.voidAfterTime
            && notional_ > risk.voidThreshold;
    }

    function _authorize(address maker_, uint256 notional_, int256 deltaBase_, bool reserved_)
        internal
    {
        _expireState(maker_);
        Risk storage risk = _risk[maker_];

        if (risk.state == FlynchTypes.MakerState.Frozen) revert MakerFrozen(maker_);
        if (risk.state == FlynchTypes.MakerState.Restricted && notional_ > risk.restrictedMaxFill) {
            revert RestrictedFillTooLarge(notional_, risk.restrictedMaxFill);
        }

        int256 nextNetBase = risk.netBase + deltaBase_;
        if (
            risk.state == FlynchTypes.MakerState.ReduceOnly
                && _abs(nextNetBase) >= _abs(risk.netBase)
        ) {
            revert PositionNotReduced(risk.netBase, nextNetBase);
        }

        if (reserved_) {
            if (notional_ > risk.reserved) {
                revert ReservationExceeded(notional_, risk.reserved);
            }
            risk.reserved -= notional_;
        } else {
            uint256 free = risk.allocated - risk.used - risk.reserved;
            if (notional_ > free) revert AllocationExceeded(notional_, free);
        }

        risk.used += notional_;
        risk.netBase = nextNetBase;
        emit QuotaChanged(maker_, risk.allocated, risk.used, risk.reserved);
    }

    function setState(
        address maker_,
        FlynchTypes.MakerState state_,
        uint64 expiry_,
        uint64 epoch_,
        uint256 restrictedMaxFill_,
        uint256 triggerTime_
    ) external onlyControl {
        Risk storage risk = _risk[maker_];
        if (epoch_ < risk.epoch) revert StaleEpoch(epoch_, risk.epoch);
        risk.epoch = epoch_;
        risk.state = state_;
        risk.stateExpiry = expiry_;
        risk.restrictedMaxFill = restrictedMaxFill_;
        if (triggerTime_ > risk.voidAfterTime) {
            risk.voidAfterTime = uint64(triggerTime_);
            risk.voidThreshold = restrictedMaxFill_;
        }
        emit StateChanged(maker_, state_, expiry_, epoch_, triggerTime_);
    }

    function revokeBudget(address maker_, uint256 amount_, uint64 epoch_) external onlyControl {
        Risk storage risk = _risk[maker_];
        if (epoch_ < risk.epoch) revert StaleEpoch(epoch_, risk.epoch);
        uint256 free = risk.allocated - risk.used - risk.reserved;
        if (amount_ > free) revert RevokeExceedsFreeAllocation(amount_, free);
        risk.epoch = epoch_;
        risk.allocated -= amount_;
        emit QuotaChanged(maker_, risk.allocated, risk.used, risk.reserved);
    }

    function grantBudget(address maker_, uint256 amount_, uint64 epoch_) external onlyControl {
        Risk storage risk = _risk[maker_];
        if (epoch_ < risk.epoch) revert StaleEpoch(epoch_, risk.epoch);
        risk.epoch = epoch_;
        risk.allocated += amount_;
        emit QuotaChanged(maker_, risk.allocated, risk.used, risk.reserved);
    }

    function _expireState(address maker_) internal {
        Risk storage risk = _risk[maker_];
        if (risk.state != FlynchTypes.MakerState.Normal && block.timestamp >= risk.stateExpiry) {
            risk.state = FlynchTypes.MakerState.Normal;
            risk.stateExpiry = 0;
            risk.restrictedMaxFill = 0;
            emit StateChanged(maker_, FlynchTypes.MakerState.Normal, 0, risk.epoch, block.timestamp);
        }
    }

    function _abs(int256 value_) internal pure returns (uint256) {
        return value_ < 0 ? uint256(-value_) : uint256(value_);
    }
}

