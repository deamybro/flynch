// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { SafeERC20 } from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import { ReentrancyGuard } from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @notice Bounded binary markets for objective onchain events.
contract FlynchMarket is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 public constant MAX_BETS = 32;

    struct Market {
        uint256 watchChainId;
        address watchContract;
        uint256 topic0;
        bytes32 conditionHash;
        uint64 deadline;
        uint64 eventTime;
        bool closed;
        bool outcome;
        uint256 totalYes;
        uint256 totalNo;
        uint256 validYes;
        uint256 validNo;
    }

    struct BetRecord {
        address bettor;
        bool yes;
        uint128 amount;
        uint64 placedAt;
    }

    IERC20 public immutable stakeToken;
    address public control;
    mapping(bytes32 marketId => Market) public markets;
    mapping(bytes32 marketId => BetRecord[]) private _bets;
    mapping(bytes32 marketId => mapping(address bettor => uint256)) public lateRefund;
    mapping(bytes32 marketId => mapping(address bettor => uint256)) public validStake;
    mapping(bytes32 marketId => mapping(address bettor => uint256)) public winningStake;
    mapping(bytes32 marketId => mapping(address bettor => bool)) public claimed;

    error UnauthorizedCaller(address caller);
    error AddressAlreadySet();
    error InvalidMarket();
    error MarketNotOpen(bytes32 marketId);
    error MarketNotClosed(bytes32 marketId);
    error TooManyBets(bytes32 marketId);
    error NothingToClaim(bytes32 marketId, address bettor);

    event ControlSet(address indexed control);
    event MarketCreated(
        bytes32 indexed marketId,
        uint256 indexed watchChainId,
        address indexed watchContract,
        uint256 topic0,
        bytes conditionData,
        uint64 deadline
    );
    event BetPlaced(
        bytes32 indexed marketId,
        address indexed bettor,
        bool yes,
        uint256 amount,
        uint256 placedAt
    );
    event MarketClosed(bytes32 indexed marketId, bool outcome, uint256 eventTime);
    event Claimed(bytes32 indexed marketId, address indexed bettor, uint256 amount);

    constructor(IERC20 stakeToken_, address owner_) Ownable(owner_) {
        if (address(stakeToken_) == address(0)) revert InvalidMarket();
        stakeToken = stakeToken_;
    }

    modifier onlyControl() {
        if (msg.sender != control) revert UnauthorizedCaller(msg.sender);
        _;
    }

    function setControl(address control_) external onlyOwner {
        if (control != address(0)) revert AddressAlreadySet();
        if (control_ == address(0)) revert InvalidMarket();
        control = control_;
        emit ControlSet(control_);
    }

    function createMarket(
        uint256 watchChainId_,
        address watchContract_,
        uint256 topic0_,
        bytes calldata conditionData_,
        uint64 deadline_,
        bytes32 salt_
    ) external returns (bytes32 marketId) {
        if (
            watchChainId_ == 0 || watchContract_ == address(0) || topic0_ == 0
                || deadline_ <= block.timestamp
        ) revert InvalidMarket();
        marketId = keccak256(
            abi.encode(
                msg.sender,
                salt_,
                watchChainId_,
                watchContract_,
                topic0_,
                keccak256(conditionData_),
                deadline_
            )
        );
        if (markets[marketId].deadline != 0) revert InvalidMarket();
        markets[marketId] = Market({
            watchChainId: watchChainId_,
            watchContract: watchContract_,
            topic0: topic0_,
            conditionHash: keccak256(conditionData_),
            deadline: deadline_,
            eventTime: 0,
            closed: false,
            outcome: false,
            totalYes: 0,
            totalNo: 0,
            validYes: 0,
            validNo: 0
        });
        emit MarketCreated(
            marketId,
            watchChainId_,
            watchContract_,
            topic0_,
            conditionData_,
            deadline_
        );
    }

    function bet(bytes32 marketId_, bool yes_, uint128 amount_) external nonReentrant {
        Market storage market = markets[marketId_];
        if (market.deadline == 0 || market.closed || block.timestamp > market.deadline) {
            revert MarketNotOpen(marketId_);
        }
        if (amount_ == 0) revert InvalidMarket();
        if (_bets[marketId_].length >= MAX_BETS) revert TooManyBets(marketId_);
        stakeToken.safeTransferFrom(msg.sender, address(this), amount_);
        _bets[marketId_].push(
            BetRecord({bettor: msg.sender, yes: yes_, amount: amount_, placedAt: uint64(block.timestamp)})
        );
        if (yes_) market.totalYes += amount_;
        else market.totalNo += amount_;
        emit BetPlaced(marketId_, msg.sender, yes_, amount_, block.timestamp);
    }

    function close(bytes32 marketId_, bool outcome_, uint64 eventTime_) external onlyControl {
        _close(marketId_, outcome_, eventTime_);
    }

    /// @notice Liveness fallback; the Reactive desk is the normal deadline path.
    function settleNoAfterDeadline(bytes32 marketId_) external {
        Market storage market = markets[marketId_];
        if (market.deadline == 0 || market.closed || block.timestamp <= market.deadline) {
            revert MarketNotOpen(marketId_);
        }
        _close(marketId_, false, market.deadline);
    }

    function claim(bytes32 marketId_) external nonReentrant returns (uint256 payout) {
        Market storage market = markets[marketId_];
        if (!market.closed) revert MarketNotClosed(marketId_);
        if (claimed[marketId_][msg.sender]) revert NothingToClaim(marketId_, msg.sender);
        claimed[marketId_][msg.sender] = true;
        payout = lateRefund[marketId_][msg.sender];
        uint256 winningTotal = market.outcome ? market.validYes : market.validNo;
        if (winningTotal == 0) {
            payout += validStake[marketId_][msg.sender];
        } else {
            payout += winningStake[marketId_][msg.sender]
                * (market.validYes + market.validNo) / winningTotal;
        }
        if (payout == 0) revert NothingToClaim(marketId_, msg.sender);
        stakeToken.safeTransfer(msg.sender, payout);
        emit Claimed(marketId_, msg.sender, payout);
    }

    function betCount(bytes32 marketId_) external view returns (uint256) {
        return _bets[marketId_].length;
    }

    function _close(bytes32 marketId_, bool outcome_, uint64 eventTime_) internal {
        Market storage market = markets[marketId_];
        if (market.deadline == 0 || market.closed) revert MarketNotOpen(marketId_);
        market.closed = true;
        market.outcome = outcome_;
        market.eventTime = eventTime_;
        BetRecord[] storage records = _bets[marketId_];
        for (uint256 i; i < records.length; ++i) {
            BetRecord storage item = records[i];
            if (item.placedAt > eventTime_) {
                lateRefund[marketId_][item.bettor] += item.amount;
            } else {
                validStake[marketId_][item.bettor] += item.amount;
                if (item.yes) market.validYes += item.amount;
                else market.validNo += item.amount;
                if (item.yes == outcome_) winningStake[marketId_][item.bettor] += item.amount;
            }
        }
        emit MarketClosed(marketId_, outcome_, eventTime_);
    }
}
