// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { ECDSA } from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import { EIP712 } from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { SafeERC20 } from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import { ReentrancyGuard } from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import { FlynchTypes } from "../shared/FlynchTypes.sol";
import { FlynchQuota } from "./FlynchQuota.sol";

contract FlynchQuoteBook is EIP712, ReentrancyGuard {
    using SafeERC20 for IERC20;

    bytes32 public constant QUOTE_TYPEHASH = keccak256(
        "Quote(address maker,address baseToken,address quoteToken,bool makerSellsBase,uint256 price,uint256 sizeBase,uint64 expiry,uint256 nonce)"
    );

    struct EscrowedFill {
        address maker;
        address taker;
        address baseToken;
        address quoteToken;
        bool makerSellsBase;
        uint256 sizeBase;
        uint256 notionalQuote;
        uint64 fillTime;
        bool finalized;
        bool voided;
    }

    FlynchQuota public immutable quota;
    uint64 public immutable escrowWindow;
    mapping(address maker => bool) public registeredMaker;
    mapping(address maker => mapping(uint256 nonce => bool)) public nonceUsed;
    mapping(address maker => mapping(uint256 nonce => uint256)) public reservedNotional;
    mapping(bytes32 fillId => EscrowedFill) public fills;

    error MakerNotRegistered(address maker);
    error QuoteExpired(uint64 expiry, uint64 currentTime);
    error InvalidSignature(address recovered, address maker);
    error InvalidFillSize(uint256 requested, uint256 quoted);
    error BaseSizeOverflow(uint256 sizeBase);
    error NonceUnavailable(address maker, uint256 nonce);
    error EscrowStillActive(uint64 finalizeAfter, uint64 currentTime);
    error FillNotPending(bytes32 fillId);
    error FillNotVoidable(bytes32 fillId);
    error ReservationTooSmall(uint256 required, uint256 reserved);

    event MakerRegistered(address indexed maker, address[] wallets);
    event QuoteCancelled(address indexed maker, uint256 indexed nonce);
    event Fill(
        bytes32 indexed fillId,
        address indexed maker,
        bool makerSellsBase,
        uint256 sizeBase,
        uint256 notionalQuote,
        uint256 price,
        uint256 fillTime,
        uint256 chainId
    );
    event FillFinalized(bytes32 indexed fillId);
    event FillVoided(bytes32 indexed fillId, uint256 triggerTime);
    event QuoteReserved(address indexed maker, uint256 indexed nonce, uint256 notional);

    constructor(FlynchQuota quota_, uint64 escrowWindow_) EIP712("FLYNCH RFQ", "1") {
        quota = quota_;
        escrowWindow = escrowWindow_;
    }

    function registerMaker(address[] calldata wallets_) external {
        registeredMaker[msg.sender] = true;
        emit MakerRegistered(msg.sender, wallets_);
    }

    function cancelQuote(uint256 nonce_) external {
        uint256 reservation = reservedNotional[msg.sender][nonce_];
        if (reservation != 0) {
            delete reservedNotional[msg.sender][nonce_];
            quota.releaseReservation(msg.sender, reservation);
        }
        nonceUsed[msg.sender][nonce_] = true;
        emit QuoteCancelled(msg.sender, nonce_);
    }

    function reserveQuote(uint256 nonce_, uint256 notional_) external {
        if (!registeredMaker[msg.sender]) revert MakerNotRegistered(msg.sender);
        if (nonceUsed[msg.sender][nonce_] || reservedNotional[msg.sender][nonce_] != 0) {
            revert NonceUnavailable(msg.sender, nonce_);
        }
        quota.reserve(msg.sender, notional_);
        reservedNotional[msg.sender][nonce_] = notional_;
        emit QuoteReserved(msg.sender, nonce_, notional_);
    }

    function quoteDigest(FlynchTypes.Quote calldata quote_) external view returns (bytes32) {
        return _hashTypedDataV4(_quoteHash(quote_));
    }

    function fill(FlynchTypes.Quote calldata quote_, bytes calldata signature_, uint256 sizeBase_)
        external
        nonReentrant
        returns (bytes32 fillId)
    {
        if (!registeredMaker[quote_.maker]) revert MakerNotRegistered(quote_.maker);
        if (block.timestamp > quote_.expiry) {
            revert QuoteExpired(quote_.expiry, uint64(block.timestamp));
        }
        if (nonceUsed[quote_.maker][quote_.nonce]) {
            revert NonceUnavailable(quote_.maker, quote_.nonce);
        }
        if (sizeBase_ == 0 || sizeBase_ > quote_.sizeBase) {
            revert InvalidFillSize(sizeBase_, quote_.sizeBase);
        }
        if (sizeBase_ > uint256(type(int256).max)) revert BaseSizeOverflow(sizeBase_);

        address recovered = ECDSA.recover(_hashTypedDataV4(_quoteHash(quote_)), signature_);
        if (recovered != quote_.maker) revert InvalidSignature(recovered, quote_.maker);

        nonceUsed[quote_.maker][quote_.nonce] = true;
        uint256 notionalQuote = sizeBase_ * quote_.price / 1e18;
        int256 deltaBase = quote_.makerSellsBase ? -int256(sizeBase_) : int256(sizeBase_);
        uint256 reservation = reservedNotional[quote_.maker][quote_.nonce];
        if (reservation != 0) {
            if (notionalQuote > reservation) {
                revert ReservationTooSmall(notionalQuote, reservation);
            }
            delete reservedNotional[quote_.maker][quote_.nonce];
            quota.authorizeReserved(quote_.maker, notionalQuote, deltaBase);
            if (reservation > notionalQuote) {
                quota.releaseReservation(quote_.maker, reservation - notionalQuote);
            }
        } else {
            quota.authorize(quote_.maker, notionalQuote, deltaBase);
        }

        fillId = keccak256(abi.encode(block.chainid, quote_.nonce));
        fills[fillId] = EscrowedFill({
            maker: quote_.maker,
            taker: msg.sender,
            baseToken: quote_.baseToken,
            quoteToken: quote_.quoteToken,
            makerSellsBase: quote_.makerSellsBase,
            sizeBase: sizeBase_,
            notionalQuote: notionalQuote,
            fillTime: uint64(block.timestamp),
            finalized: false,
            voided: false
        });

        if (quote_.makerSellsBase) {
            IERC20(quote_.baseToken).safeTransferFrom(quote_.maker, address(this), sizeBase_);
            IERC20(quote_.quoteToken).safeTransferFrom(msg.sender, address(this), notionalQuote);
        } else {
            IERC20(quote_.quoteToken).safeTransferFrom(quote_.maker, address(this), notionalQuote);
            IERC20(quote_.baseToken).safeTransferFrom(msg.sender, address(this), sizeBase_);
        }

        emit Fill(
            fillId,
            quote_.maker,
            quote_.makerSellsBase,
            sizeBase_,
            notionalQuote,
            quote_.price,
            block.timestamp,
            block.chainid
        );
    }

    function finalize(bytes32 fillId_) external nonReentrant {
        EscrowedFill storage pending = fills[fillId_];
        if (pending.maker == address(0) || pending.finalized || pending.voided) {
            revert FillNotPending(fillId_);
        }
        uint64 finalizeAfter = pending.fillTime + escrowWindow;
        if (block.timestamp < finalizeAfter) {
            revert EscrowStillActive(finalizeAfter, uint64(block.timestamp));
        }
        pending.finalized = true;

        if (pending.makerSellsBase) {
            IERC20(pending.baseToken).safeTransfer(pending.taker, pending.sizeBase);
            IERC20(pending.quoteToken).safeTransfer(pending.maker, pending.notionalQuote);
        } else {
            IERC20(pending.quoteToken).safeTransfer(pending.taker, pending.notionalQuote);
            IERC20(pending.baseToken).safeTransfer(pending.maker, pending.sizeBase);
        }
        emit FillFinalized(fillId_);
    }

    function voidFill(bytes32 fillId_) external nonReentrant {
        EscrowedFill storage pending = fills[fillId_];
        if (pending.maker == address(0) || pending.finalized || pending.voided) {
            revert FillNotPending(fillId_);
        }
        if (!quota.shouldVoid(pending.maker, pending.fillTime, pending.notionalQuote)) {
            revert FillNotVoidable(fillId_);
        }
        pending.voided = true;
        int256 deltaBase = pending.makerSellsBase
            ? -int256(pending.sizeBase)
            : int256(pending.sizeBase);
        quota.releaseExposure(pending.maker, pending.notionalQuote, deltaBase);

        if (pending.makerSellsBase) {
            IERC20(pending.baseToken).safeTransfer(pending.maker, pending.sizeBase);
            IERC20(pending.quoteToken).safeTransfer(pending.taker, pending.notionalQuote);
        } else {
            IERC20(pending.quoteToken).safeTransfer(pending.maker, pending.notionalQuote);
            IERC20(pending.baseToken).safeTransfer(pending.taker, pending.sizeBase);
        }
        emit FillVoided(fillId_, quota.riskOf(pending.maker).voidAfterTime);
    }

    function _quoteHash(FlynchTypes.Quote calldata quote_) internal pure returns (bytes32) {
        return keccak256(
            abi.encode(
                QUOTE_TYPEHASH,
                quote_.maker,
                quote_.baseToken,
                quote_.quoteToken,
                quote_.makerSellsBase,
                quote_.price,
                quote_.sizeBase,
                quote_.expiry,
                quote_.nonce
            )
        );
    }
}

