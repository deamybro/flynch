// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

library FlynchTypes {
    enum MakerState {
        Normal,
        Restricted,
        ReduceOnly,
        Frozen,
        Recovery
    }

    struct Quote {
        address maker;
        address baseToken;
        address quoteToken;
        bool makerSellsBase;
        uint256 price;
        uint256 sizeBase;
        uint64 expiry;
        uint256 nonce;
    }
}

