// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { IReactive } from "reactive-lib/interfaces/IReactive.sol";
import { ISystemContract } from "reactive-lib/interfaces/ISystemContract.sol";
import { FlynchDesk } from "../src/reactive/FlynchDesk.sol";

contract MockDeskSystem is ISystemContract {
    CallbackConfiguration_V_1_0[] internal _callbacks;
    uint256 public subscriptions;

    receive() external payable { }
    function debt(address) external pure returns (uint256) { return 0; }
    function subscribe(uint256, address, uint256, uint256, uint256, uint256) external {
        ++subscriptions;
    }
    function unsubscribe(uint256, address, uint256, uint256, uint256, uint256) external { }
    function requestCallback(CallbackVersion, bytes memory) external { }
    function requestCallbackV_1_0(CallbackConfiguration_V_1_0 memory config_) external {
        _callbacks.push(config_);
    }
    function callbackCount() external view returns (uint256) { return _callbacks.length; }
    function callbackAt(uint256 index_)
        external
        view
        returns (uint256 chainId, address recipient, uint64 gasLimit, bytes memory payload)
    {
        CallbackConfiguration_V_1_0 storage item = _callbacks[index_];
        return (item.chainId, item.recipient, item.gasLimit, item.payload);
    }
}

contract FlynchDeskTest is Test {
    address internal constant SYSTEM = 0x8888888888888888888888888888888888888888;
    address internal baseBook = makeAddr("baseBook");
    address internal baseControl = makeAddr("baseControl");
    address internal uniBook = makeAddr("uniBook");
    address internal uniControl = makeAddr("uniControl");
    address internal maker = makeAddr("maker");
    address internal baseMarket = makeAddr("baseMarket");
    address internal uniMarket = makeAddr("uniMarket");
    address internal baseReference = makeAddr("baseReference");
    address internal uniReference = makeAddr("uniReference");
    FlynchDesk internal desk;

    function setUp() external {
        MockDeskSystem implementation = new MockDeskSystem();
        vm.etch(SYSTEM, address(implementation).code);
        desk = new FlynchDesk(address(this), baseBook, baseControl, uniBook, uniControl);
        desk.configureMaker(maker, 10_000 ether, 20_000 ether, 3, 2_000 ether);
        desk.configureP1(baseMarket, uniMarket, baseReference, uniReference, 500);
    }

    function testMarketSubscriptionDecisionAndDeadlineCallbacks() external {
        bytes32 marketId = keccak256("market-1");
        address decisionSource = makeAddr("decisionSource");
        IReactive.LogRecord memory created = IReactive.LogRecord({
            chainId: desk.BASE_SEPOLIA(),
            contractAddress: baseMarket,
            topic0: desk.MARKET_CREATED_TOPIC(),
            topic1: uint256(marketId),
            topic2: desk.UNICHAIN_SEPOLIA(),
            topic3: uint256(uint160(decisionSource)),
            data: abi.encode(desk.DECISION_TOPIC(), abi.encode(true), uint64(500)),
            blockNumber: 1,
            opCode: 4,
            blockHash: 2,
            txHash: 3,
            logIndex: 0
        });
        vm.prank(SYSTEM);
        desk.react(created);
        assertEq(MockDeskSystem(payable(SYSTEM)).subscriptions(), 10);

        IReactive.LogRecord memory decision = IReactive.LogRecord({
            chainId: desk.UNICHAIN_SEPOLIA(),
            contractAddress: decisionSource,
            topic0: desk.DECISION_TOPIC(),
            topic1: uint256(marketId),
            topic2: 0,
            topic3: 0,
            data: abi.encode(true, uint256(120)),
            blockNumber: 2,
            opCode: 2,
            blockHash: 3,
            txHash: 4,
            logIndex: 0
        });
        vm.prank(SYSTEM);
        desk.react(decision);
        assertEq(MockDeskSystem(payable(SYSTEM)).callbackCount(), 2);
    }

    function testPriceMoveRestrictsOppositeChain() external {
        IReactive.LogRecord memory moved = IReactive.LogRecord({
            chainId: desk.BASE_SEPOLIA(),
            contractAddress: baseReference,
            topic0: desk.PRICE_MOVED_TOPIC(),
            topic1: uint256(uint160(maker)),
            topic2: 0,
            topic3: 0,
            data: abi.encode(uint256(1_000 ether), uint256(900 ether), uint256(200)),
            blockNumber: 2,
            opCode: 2,
            blockHash: 3,
            txHash: 4,
            logIndex: 0
        });
        vm.prank(SYSTEM);
        desk.react(moved);
        assertEq(MockDeskSystem(payable(SYSTEM)).callbackCount(), 1);
        (uint256 chainId, address recipient,,) = MockDeskSystem(payable(SYSTEM)).callbackAt(0);
        assertEq(chainId, desk.UNICHAIN_SEPOLIA());
        assertEq(recipient, uniControl);
    }

    function testRebalanceGrantWaitsForRevokeAcknowledgement() external {
        bytes32 commandId = desk.startRebalance(maker, 5_000 ether, true);
        assertEq(MockDeskSystem(payable(SYSTEM)).callbackCount(), 1);
        (uint256 firstChain, address firstRecipient,,) =
            MockDeskSystem(payable(SYSTEM)).callbackAt(0);
        assertEq(firstChain, desk.BASE_SEPOLIA());
        assertEq(firstRecipient, baseControl);

        IReactive.LogRecord memory ack = IReactive.LogRecord({
            chainId: desk.BASE_SEPOLIA(),
            contractAddress: baseControl,
            topic0: desk.ACK_TOPIC(),
            topic1: uint256(commandId),
            topic2: desk.BASE_SEPOLIA(),
            topic3: 0,
            data: abi.encode(true),
            blockNumber: 2,
            opCode: 3,
            blockHash: 3,
            txHash: 4,
            logIndex: 0
        });
        vm.prank(SYSTEM);
        desk.react(ack);
        assertEq(MockDeskSystem(payable(SYSTEM)).callbackCount(), 2);
        (uint256 secondChain, address secondRecipient,,) =
            MockDeskSystem(payable(SYSTEM)).callbackAt(1);
        assertEq(secondChain, desk.UNICHAIN_SEPOLIA());
        assertEq(secondRecipient, uniControl);
    }

    function testCrossChainWindowBreachRequestsBothCallbacksAndDeduplicates() external {
        IReactive.LogRecord memory first = _fillRecord(
            desk.BASE_SEPOLIA(), baseBook, keccak256("fill-1"), 6_000 ether, 1 ether, 100
        );
        IReactive.LogRecord memory second = _fillRecord(
            desk.UNICHAIN_SEPOLIA(), uniBook, keccak256("fill-2"), 6_000 ether, 1 ether, 101
        );

        vm.prank(SYSTEM);
        desk.react(first);
        assertEq(MockDeskSystem(payable(SYSTEM)).callbackCount(), 0);

        vm.prank(SYSTEM);
        desk.react(second);
        assertEq(MockDeskSystem(payable(SYSTEM)).callbackCount(), 2);
        (uint256 chain0, address recipient0, uint64 gas0,) =
            MockDeskSystem(payable(SYSTEM)).callbackAt(0);
        (uint256 chain1, address recipient1, uint64 gas1,) =
            MockDeskSystem(payable(SYSTEM)).callbackAt(1);
        assertEq(chain0, desk.BASE_SEPOLIA());
        assertEq(recipient0, baseControl);
        assertEq(chain1, desk.UNICHAIN_SEPOLIA());
        assertEq(recipient1, uniControl);
        assertEq(gas0, 500_000);
        assertEq(gas1, 500_000);

        vm.prank(SYSTEM);
        desk.react(second);
        assertEq(MockDeskSystem(payable(SYSTEM)).callbackCount(), 2);
        (uint256 gross,, uint32 count) = desk.windowTotals(maker, 101);
        assertEq(gross, 12_000 ether);
        assertEq(count, 2);
    }

    function _fillRecord(
        uint256 chainId_,
        address book_,
        bytes32 fillId_,
        uint256 notional_,
        uint256 size_,
        uint256 time_
    ) internal view returns (IReactive.LogRecord memory) {
        return IReactive.LogRecord({
            chainId: chainId_,
            contractAddress: book_,
            topic0: desk.FILL_TOPIC(),
            topic1: uint256(fillId_),
            topic2: uint256(uint160(maker)),
            topic3: 0,
            data: abi.encode(true, size_, notional_, 1_000 ether, time_, chainId_),
            blockNumber: 1,
            opCode: 0,
            blockHash: 2,
            txHash: 3,
            logIndex: 0
        });
    }
}
