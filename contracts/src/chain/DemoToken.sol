// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { ERC20 } from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract DemoToken is ERC20 {
    uint256 public constant FAUCET_AMOUNT = 1_000_000 ether;
    mapping(address account => uint64 lastMintDay) public lastMintDay;

    error FaucetAlreadyUsedToday(address account, uint64 day);

    constructor(string memory name_, string memory symbol_) ERC20(name_, symbol_) { }

    function faucet() external {
        uint64 day = uint64(block.timestamp / 1 days);
        if (lastMintDay[msg.sender] == day + 1) {
            revert FaucetAlreadyUsedToday(msg.sender, day);
        }
        lastMintDay[msg.sender] = day + 1;
        _mint(msg.sender, FAUCET_AMOUNT);
    }
}

