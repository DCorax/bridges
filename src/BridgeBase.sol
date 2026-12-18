// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ReentrancyGuardTransient} from "@openzeppelin/contracts/utils/ReentrancyGuardTransient.sol";

contract BridgeBase is Ownable, Pausable, ReentrancyGuardTransient {
    using SafeERC20 for IERC20;

    uint256 public depositNonce;
    mapping(address => bool) public supportedTokens;
    mapping(uint256 => bool) public supportedDestinations;

    event TokensLocked(
        address indexed token,
        address indexed sender,
        uint256 amount,
        uint256 indexed destinationChainId,
        bytes32 recipient,
        uint256 depositNonce
    );

    event SupportedTokenUpdated(address indexed token, bool supported);
    event SupportedDestinationUpdated(uint256 indexed chainId, bool supported);

    error InvalidToken();
    error InvalidAmount();
    error InvalidRecipient();
    error UnsupportedToken();
    error UnsupportedDestination();

    constructor() Ownable(msg.sender) {}

    function setSupportedToken(address token, bool supported) external onlyOwner {
        if (token == address(0)) revert InvalidToken();
        supportedTokens[token] = supported;
        emit SupportedTokenUpdated(token, supported);
    }

    function setSupportedDestination(uint256 chainId, bool supported) external onlyOwner {
        if (chainId == 0 || chainId == block.chainid) revert UnsupportedDestination();
        supportedDestinations[chainId] = supported;
        emit SupportedDestinationUpdated(chainId, supported);
    }

    function lockTokens(address token, uint256 amount, uint256 destinationChainId, bytes32 recipient)
        external
        nonReentrant
        whenNotPaused
    {
        if (token == address(0)) revert InvalidToken();
        if (amount == 0) revert InvalidAmount();
        if (recipient == bytes32(0)) revert InvalidRecipient();
        if (!supportedTokens[token]) revert UnsupportedToken();
        if (!supportedDestinations[destinationChainId]) revert UnsupportedDestination();
        uint256 balanceBefore = IERC20(token).balanceOf(address(this));
        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        uint256 received = IERC20(token).balanceOf(address(this)) - balanceBefore;
        if (received == 0) revert InvalidAmount();
        uint256 nonce = depositNonce;
        depositNonce = nonce + 1;
        emit TokensLocked(token, msg.sender, received, destinationChainId, recipient, nonce);
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }
}
