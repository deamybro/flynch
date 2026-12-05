// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";

/// @notice Labelled demo fallback used when a deterministic v4 testnet pool is unavailable.
contract FlynchReferencePool is Ownable {
    uint256 public price;

    event PriceMoved(
        address indexed maker,
        uint256 oldPrice,
        uint256 newPrice,
        uint256 eventTime
    );
    event Decision(bytes32 indexed marketId, bool outcome, uint256 eventTime);

    constructor(address owner_, uint256 initialPrice_) Ownable(owner_) {
        price = initialPrice_;
    }

    function movePrice(address maker_, uint256 newPrice_) external onlyOwner {
        uint256 oldPrice = price;
        price = newPrice_;
        emit PriceMoved(maker_, oldPrice, newPrice_, block.timestamp);
    }

    function decide(bytes32 marketId_, bool outcome_) external onlyOwner {
        emit Decision(marketId_, outcome_, block.timestamp);
    }
}
