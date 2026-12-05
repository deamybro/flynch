// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";
import { AbstractReactive } from "reactive-lib/base/AbstractReactive.sol";
import { IReactive } from "reactive-lib/interfaces/IReactive.sol";
import { ISystemContract } from "reactive-lib/interfaces/ISystemContract.sol";
import { FlynchControl } from "../chain/FlynchControl.sol";
import { FlynchMarket } from "../chain/FlynchMarket.sol";
import { FlynchTypes } from "../shared/FlynchTypes.sol";

/// @notice Aggregates fills from Base and Unichain and applies global maker limits.
contract FlynchDesk is AbstractReactive, Ownable {
    uint256 public constant BASE_SEPOLIA = 84_532;
    uint256 public constant UNICHAIN_SEPOLIA = 1_301;
    uint64 public constant CALLBACK_GAS_LIMIT = 500_000;
    uint64 public constant BUCKET_WIDTH = 2 seconds;
    uint8 public constant BUCKET_COUNT = 6;
    uint64 public constant STATE_DURATION = 30 seconds;
    uint256 public constant FILL_TOPIC =
        uint256(keccak256("Fill(bytes32,address,bool,uint256,uint256,uint256,uint256,uint256)"));
    uint256 public constant MARKET_CREATED_TOPIC = uint256(
        keccak256("MarketCreated(bytes32,uint256,address,uint256,bytes,uint64)")
    );
    uint256 public constant DECISION_TOPIC =
        uint256(keccak256("Decision(bytes32,bool,uint256)"));
    uint256 public constant PRICE_MOVED_TOPIC =
        uint256(keccak256("PriceMoved(address,uint256,uint256,uint256)"));
    uint256 public constant ACK_TOPIC = uint256(keccak256("Ack(bytes32,uint256,bool)"));
    uint256 public constant CRON10_TOPIC =
        0x04463f7c1651e6b9774d7f85c85bb94654e3c46ca79b0c16fb16d4183307b687;
    address public constant CRON_EMITTER = 0x0000000000000000000000000000000000fffFfF;

    struct ChainConfig {
        address quoteBook;
        address control;
    }

    struct MakerLimit {
        uint256 grossLimit;
        uint256 freezeGross;
        uint32 countLimit;
        uint256 restrictedMaxFill;
        bool enabled;
    }

    struct Bucket {
        uint64 id;
        uint32 count;
        uint256 gross;
        int256 netBase;
    }

    struct StateCommand {
        bytes32 commandId;
        address maker;
        FlynchTypes.MakerState state;
        uint64 expiry;
        uint64 epoch;
        uint64 sequence;
        uint256 restrictedMaxFill;
        uint256 triggerTime;
    }

    struct P1Config {
        address baseMarket;
        address unichainMarket;
        address baseReference;
        address unichainReference;
        uint16 priceMoveBps;
        bool enabled;
    }

    struct MarketRoute {
        uint256 watchChainId;
        address watchContract;
        uint256 topic0;
        uint64 deadline;
        bool closeRequested;
    }

    struct Rebalance {
        address maker;
        uint256 amount;
        uint64 epoch;
        uint64 grantSequence;
        bool fromBase;
        bool grantSent;
    }

    ChainConfig public base;
    ChainConfig public unichain;
    mapping(address maker => MakerLimit) public makerLimits;
    mapping(address maker => mapping(uint8 index => Bucket)) private _buckets;
    mapping(bytes32 fillId => bool) public processedFill;
    mapping(address maker => uint64) public epoch;
    mapping(address maker => uint64) public sequence;
    P1Config public p1;
    mapping(bytes32 marketId => MarketRoute) public marketRoutes;
    mapping(bytes32 marketId => uint64) public marketSequence;
    bytes32[] public marketIds;
    uint256 public activeMarkets;
    bool public deadlineCronActive;
    mapping(bytes32 revokeCommandId => Rebalance) public rebalances;

    error UnexpectedLog(uint256 chainId, address emitter, uint256 topic0);
    error InvalidConfiguration();

    event MakerLimitConfigured(
        address indexed maker,
        uint256 grossLimit,
        uint256 freezeGross,
        uint32 countLimit,
        uint256 restrictedMaxFill
    );
    event FillCounted(
        bytes32 indexed fillId,
        address indexed maker,
        uint256 gross,
        int256 netBase,
        uint32 count
    );
    event CommandRequested(
        bytes32 indexed commandId,
        address indexed maker,
        uint64 epoch,
        FlynchTypes.MakerState state,
        uint64 expiry,
        uint64 sequence,
        uint256 restrictedMaxFill,
        uint256 triggerTime
    );
    event MarketTracked(
        bytes32 indexed marketId,
        uint256 indexed watchChainId,
        address indexed watchContract,
        uint64 deadline
    );
    event MarketCloseRequested(bytes32 indexed marketId, bool outcome, uint256 eventTime);
    event PriceRestrictionRequested(
        address indexed maker, uint256 indexed destinationChainId, uint256 eventTime
    );
    event RebalanceStarted(
        bytes32 indexed commandId, address indexed maker, uint256 amount, bool fromBase
    );
    event RebalanceGrantRequested(
        bytes32 indexed commandId, address indexed maker, uint256 amount, uint256 destinationChainId
    );

    constructor(
        address owner_,
        address baseQuoteBook_,
        address baseControl_,
        address unichainQuoteBook_,
        address unichainControl_
    ) AbstractReactive() Ownable(owner_) {
        if (
            baseQuoteBook_ == address(0) || baseControl_ == address(0)
                || unichainQuoteBook_ == address(0) || unichainControl_ == address(0)
        ) revert InvalidConfiguration();
        base = ChainConfig(baseQuoteBook_, baseControl_);
        unichain = ChainConfig(unichainQuoteBook_, unichainControl_);
        SYSTEM.subscribe(
            BASE_SEPOLIA,
            baseQuoteBook_,
            FILL_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
        SYSTEM.subscribe(
            UNICHAIN_SEPOLIA,
            unichainQuoteBook_,
            FILL_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
        SYSTEM.subscribe(
            BASE_SEPOLIA,
            base.control,
            ACK_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
        SYSTEM.subscribe(
            UNICHAIN_SEPOLIA,
            unichain.control,
            ACK_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    function configureMaker(
        address maker_,
        uint256 grossLimit_,
        uint256 freezeGross_,
        uint32 countLimit_,
        uint256 restrictedMaxFill_
    ) external onlyOwner {
        if (
            maker_ == address(0) || grossLimit_ == 0 || freezeGross_ < grossLimit_
                || countLimit_ == 0
        ) revert InvalidConfiguration();
        makerLimits[maker_] = MakerLimit({
            grossLimit: grossLimit_,
            freezeGross: freezeGross_,
            countLimit: countLimit_,
            restrictedMaxFill: restrictedMaxFill_,
            enabled: true
        });
        emit MakerLimitConfigured(
            maker_, grossLimit_, freezeGross_, countLimit_, restrictedMaxFill_
        );
    }

    function configureP1(
        address baseMarket_,
        address unichainMarket_,
        address baseReference_,
        address unichainReference_,
        uint16 priceMoveBps_
    ) external onlyOwner {
        if (
            p1.enabled || baseMarket_ == address(0) || unichainMarket_ == address(0)
                || baseReference_ == address(0) || unichainReference_ == address(0)
                || priceMoveBps_ == 0
        ) revert InvalidConfiguration();
        p1 = P1Config({
            baseMarket: baseMarket_,
            unichainMarket: unichainMarket_,
            baseReference: baseReference_,
            unichainReference: unichainReference_,
            priceMoveBps: priceMoveBps_,
            enabled: true
        });
        SYSTEM.subscribe(
            BASE_SEPOLIA,
            baseMarket_,
            MARKET_CREATED_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
        SYSTEM.subscribe(
            UNICHAIN_SEPOLIA,
            unichainMarket_,
            MARKET_CREATED_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
        SYSTEM.subscribe(
            BASE_SEPOLIA,
            baseReference_,
            PRICE_MOVED_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
        SYSTEM.subscribe(
            UNICHAIN_SEPOLIA,
            unichainReference_,
            PRICE_MOVED_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    function react(IReactive.LogRecord calldata log_) external onlySystem {
        if (_isExpectedFill(log_)) {
            _handleFill(log_);
        } else if (_isMarketCreated(log_)) {
            _handleMarketCreated(log_);
        } else if (log_.topic0 == DECISION_TOPIC) {
            _handleDecision(log_);
        } else if (_isPriceMove(log_)) {
            _handlePriceMove(log_);
        } else if (log_.topic0 == ACK_TOPIC) {
            _handleAck(log_);
        } else if (
            log_.chainId == block.chainid && log_.contractAddress == CRON_EMITTER
                && log_.topic0 == CRON10_TOPIC
        ) {
            _handleCron();
        }
    }

    function startRebalance(address maker_, uint256 amount_, bool fromBase_)
        external
        onlyOwner
        returns (bytes32 commandId)
    {
        if (maker_ == address(0) || amount_ == 0) revert InvalidConfiguration();
        uint64 nextEpoch = ++epoch[maker_];
        uint64 revokeSequence = ++sequence[maker_];
        uint64 grantSequence = ++sequence[maker_];
        commandId = keccak256(abi.encode("REVOKE", maker_, amount_, nextEpoch, fromBase_));
        rebalances[commandId] = Rebalance({
            maker: maker_,
            amount: amount_,
            epoch: nextEpoch,
            grantSequence: grantSequence,
            fromBase: fromBase_,
            grantSent: false
        });
        bytes memory payload = abi.encodeWithSelector(
            FlynchControl.revokeBudget.selector,
            address(0),
            commandId,
            maker_,
            amount_,
            nextEpoch,
            revokeSequence
        );
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: fromBase_ ? BASE_SEPOLIA : UNICHAIN_SEPOLIA,
                recipient: fromBase_ ? base.control : unichain.control,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );
        emit RebalanceStarted(commandId, maker_, amount_, fromBase_);
    }

    function _handleFill(IReactive.LogRecord calldata log_) internal {
        bytes32 fillId = bytes32(log_.topic1);
        if (processedFill[fillId]) return;
        processedFill[fillId] = true;

        address maker = address(uint160(log_.topic2));
        (bool makerSellsBase, uint256 sizeBase, uint256 notionalQuote,, uint256 fillTime,) =
            abi.decode(log_.data, (bool, uint256, uint256, uint256, uint256, uint256));
        _addFill(maker, makerSellsBase, sizeBase, notionalQuote, uint64(fillTime));
        (uint256 gross, int256 netBase, uint32 count) = windowTotals(maker, uint64(fillTime));
        emit FillCounted(fillId, maker, gross, netBase, count);

        _evaluateAndRequest(fillId, maker, uint64(fillTime), gross, count);
    }

    function _handleMarketCreated(IReactive.LogRecord calldata log_) internal {
        bytes32 marketId = bytes32(log_.topic1);
        uint256 watchChainId = log_.topic2;
        address watchContract = address(uint160(log_.topic3));
        (uint256 topic0,, uint64 deadline) = abi.decode(log_.data, (uint256, bytes, uint64));
        if (marketRoutes[marketId].deadline == 0) marketIds.push(marketId);
        if (marketRoutes[marketId].deadline == 0) {
            ++activeMarkets;
            if (!deadlineCronActive) {
                deadlineCronActive = true;
                SYSTEM.subscribe(
                    block.chainid,
                    CRON_EMITTER,
                    CRON10_TOPIC,
                    REACTIVE_IGNORE,
                    REACTIVE_IGNORE,
                    REACTIVE_IGNORE
                );
            }
        }
        marketRoutes[marketId] = MarketRoute({
            watchChainId: watchChainId,
            watchContract: watchContract,
            topic0: topic0,
            deadline: deadline,
            closeRequested: false
        });
        SYSTEM.subscribe(
            watchChainId,
            watchContract,
            topic0,
            uint256(marketId),
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
        emit MarketTracked(marketId, watchChainId, watchContract, deadline);
    }

    function _handleDecision(IReactive.LogRecord calldata log_) internal {
        bytes32 marketId = bytes32(log_.topic1);
        MarketRoute storage route = marketRoutes[marketId];
        if (
            route.deadline == 0 || route.closeRequested || log_.chainId != route.watchChainId
                || log_.contractAddress != route.watchContract || log_.topic0 != route.topic0
        ) return;
        (bool outcome, uint256 eventTime) = abi.decode(log_.data, (bool, uint256));
        route.closeRequested = true;
        _requestMarketClose(marketId, outcome, uint64(eventTime));
        _marketClosed(marketId, route);
    }

    function _handlePriceMove(IReactive.LogRecord calldata log_) internal {
        address maker = address(uint160(log_.topic1));
        (uint256 oldPrice, uint256 newPrice, uint256 eventTime) =
            abi.decode(log_.data, (uint256, uint256, uint256));
        if (oldPrice == 0) return;
        uint256 change = oldPrice > newPrice ? oldPrice - newPrice : newPrice - oldPrice;
        if (change * 10_000 < oldPrice * p1.priceMoveBps) return;
        MakerLimit memory limit = makerLimits[maker];
        if (!limit.enabled) return;
        uint64 nextEpoch = ++epoch[maker];
        uint64 nextSequence = ++sequence[maker];
        bytes32 commandId = keccak256(abi.encode("PRICE", maker, log_.txHash, log_.logIndex));
        StateCommand memory command = StateCommand({
            commandId: commandId,
            maker: maker,
            state: FlynchTypes.MakerState.Restricted,
            expiry: uint64(eventTime) + STATE_DURATION,
            epoch: nextEpoch,
            sequence: nextSequence,
            restrictedMaxFill: limit.restrictedMaxFill,
            triggerTime: eventTime
        });
        if (log_.chainId == BASE_SEPOLIA) {
            _requestState(UNICHAIN_SEPOLIA, unichain.control, command);
            emit PriceRestrictionRequested(maker, UNICHAIN_SEPOLIA, eventTime);
        } else {
            _requestState(BASE_SEPOLIA, base.control, command);
            emit PriceRestrictionRequested(maker, BASE_SEPOLIA, eventTime);
        }
    }

    function _handleAck(IReactive.LogRecord calldata log_) internal {
        bytes32 revokeCommandId = bytes32(log_.topic1);
        Rebalance storage item = rebalances[revokeCommandId];
        if (item.maker == address(0) || item.grantSent) return;
        uint256 expectedChain = item.fromBase ? BASE_SEPOLIA : UNICHAIN_SEPOLIA;
        address expectedControl = item.fromBase ? base.control : unichain.control;
        if (log_.topic2 != expectedChain || log_.contractAddress != expectedControl) return;
        bool applied = abi.decode(log_.data, (bool));
        if (!applied) return;
        item.grantSent = true;
        bytes32 grantCommandId = keccak256(abi.encode("GRANT", revokeCommandId));
        bytes memory payload = abi.encodeWithSelector(
            FlynchControl.grantBudget.selector,
            address(0),
            grantCommandId,
            item.maker,
            item.amount,
            item.epoch,
            item.grantSequence
        );
        uint256 destinationChain = item.fromBase ? UNICHAIN_SEPOLIA : BASE_SEPOLIA;
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: destinationChain,
                recipient: item.fromBase ? unichain.control : base.control,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );
        emit RebalanceGrantRequested(
            grantCommandId, item.maker, item.amount, destinationChain
        );
    }

    function _handleCron() internal {
        uint256 handled;
        for (uint256 i; i < marketIds.length && handled < 8; ++i) {
            bytes32 marketId = marketIds[i];
            MarketRoute storage route = marketRoutes[marketId];
            if (!route.closeRequested && route.deadline < block.timestamp) {
                route.closeRequested = true;
                _requestMarketClose(marketId, false, route.deadline);
                _marketClosed(marketId, route);
                ++handled;
            }
        }
    }

    function _marketClosed(bytes32 marketId_, MarketRoute storage route_) internal {
        if (activeMarkets != 0) --activeMarkets;
        if (activeMarkets == 0 && deadlineCronActive) {
            deadlineCronActive = false;
            SYSTEM.unsubscribe(
                block.chainid,
                CRON_EMITTER,
                CRON10_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
        }
        SYSTEM.unsubscribe(
            route_.watchChainId,
            route_.watchContract,
            route_.topic0,
            uint256(marketId_),
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    function _requestMarketClose(bytes32 marketId_, bool outcome_, uint64 eventTime_) internal {
        uint64 nextSequence = ++marketSequence[marketId_];
        bytes32 commandId = keccak256(abi.encode("CLOSE", marketId_, nextSequence, outcome_));
        bytes memory payload = abi.encodeWithSelector(
            FlynchControl.closeMarket.selector,
            address(0),
            commandId,
            marketId_,
            outcome_,
            eventTime_,
            nextSequence
        );
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: BASE_SEPOLIA,
                recipient: base.control,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: UNICHAIN_SEPOLIA,
                recipient: unichain.control,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );
        emit MarketCloseRequested(marketId_, outcome_, eventTime_);
    }

    function _evaluateAndRequest(
        bytes32 fillId,
        address maker,
        uint64 fillTime,
        uint256 gross,
        uint32 count
    ) internal {
        MakerLimit memory limit = makerLimits[maker];
        if (!limit.enabled || (gross <= limit.grossLimit && count <= limit.countLimit)) return;

        FlynchTypes.MakerState state = gross >= limit.freezeGross
            ? FlynchTypes.MakerState.Frozen
            : FlynchTypes.MakerState.Restricted;
        uint64 nextEpoch = ++epoch[maker];
        uint64 nextSequence = ++sequence[maker];
        bytes32 commandId = keccak256(abi.encode(fillId, maker, nextEpoch, state));
        uint64 expiry = fillTime + STATE_DURATION;
        StateCommand memory command = StateCommand({
            commandId: commandId,
            maker: maker,
            state: state,
            expiry: expiry,
            epoch: nextEpoch,
            sequence: nextSequence,
            restrictedMaxFill: limit.restrictedMaxFill,
            triggerTime: fillTime
        });
        _requestState(BASE_SEPOLIA, base.control, command);
        _requestState(UNICHAIN_SEPOLIA, unichain.control, command);
        _emitCommand(command);
    }

    function windowTotals(address maker_, uint64 atTime_)
        public
        view
        returns (uint256 gross, int256 netBase, uint32 count)
    {
        uint64 currentBucket = atTime_ / BUCKET_WIDTH;
        for (uint8 i; i < BUCKET_COUNT; ++i) {
            Bucket storage bucket = _buckets[maker_][i];
            if (bucket.id <= currentBucket && currentBucket - bucket.id < BUCKET_COUNT) {
                gross += bucket.gross;
                netBase += bucket.netBase;
                count += bucket.count;
            }
        }
    }

    function _addFill(
        address maker_,
        bool makerSellsBase_,
        uint256 sizeBase_,
        uint256 notionalQuote_,
        uint64 fillTime_
    ) internal {
        uint64 bucketId = fillTime_ / BUCKET_WIDTH;
        uint8 index = uint8(bucketId % BUCKET_COUNT);
        Bucket storage bucket = _buckets[maker_][index];
        if (bucket.id != bucketId) {
            bucket.id = bucketId;
            bucket.count = 0;
            bucket.gross = 0;
            bucket.netBase = 0;
        }
        bucket.gross += notionalQuote_;
        bucket.netBase += makerSellsBase_ ? -int256(sizeBase_) : int256(sizeBase_);
        bucket.count += 1;
    }

    function _requestState(uint256 chainId_, address control_, StateCommand memory command_)
        internal
    {
        bytes memory payload = abi.encodeWithSelector(
            FlynchControl.setState.selector,
            address(0),
            command_.commandId,
            command_.maker,
            command_.state,
            command_.expiry,
            command_.epoch,
            command_.sequence,
            command_.restrictedMaxFill,
            command_.triggerTime
        );
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: chainId_,
                recipient: control_,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );
    }

    function _emitCommand(StateCommand memory command_) internal {
        emit CommandRequested(
            command_.commandId,
            command_.maker,
            command_.epoch,
            command_.state,
            command_.expiry,
            command_.sequence,
            command_.restrictedMaxFill,
            command_.triggerTime
        );
    }

    function _isExpectedFill(IReactive.LogRecord calldata log_) internal view returns (bool) {
        if (log_.topic0 != FILL_TOPIC) return false;
        return (log_.chainId == BASE_SEPOLIA && log_.contractAddress == base.quoteBook)
            || (log_.chainId == UNICHAIN_SEPOLIA && log_.contractAddress == unichain.quoteBook);
    }

    function _isMarketCreated(IReactive.LogRecord calldata log_) internal view returns (bool) {
        if (!p1.enabled || log_.topic0 != MARKET_CREATED_TOPIC) return false;
        return (log_.chainId == BASE_SEPOLIA && log_.contractAddress == p1.baseMarket)
            || (log_.chainId == UNICHAIN_SEPOLIA && log_.contractAddress == p1.unichainMarket);
    }

    function _isPriceMove(IReactive.LogRecord calldata log_) internal view returns (bool) {
        if (!p1.enabled || log_.topic0 != PRICE_MOVED_TOPIC) return false;
        return (log_.chainId == BASE_SEPOLIA && log_.contractAddress == p1.baseReference)
            || (log_.chainId == UNICHAIN_SEPOLIA && log_.contractAddress == p1.unichainReference);
    }
}
