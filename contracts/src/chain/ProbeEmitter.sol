// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

contract ProbeEmitter {
    event Ping(bytes32 indexed pingId, uint256 originTimestamp);

    function ping(bytes32 pingId_) external {
        emit Ping(pingId_, block.timestamp);
    }
}

