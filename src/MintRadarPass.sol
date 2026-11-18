// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title MintRadarPass
/// @notice Free soulbound "MintRadar Pass" (MRP) for Agent ID holders.
/// @dev Free to mint (gas only), 1 per address, only for Agent ID holders
///      (SPACE ID Agent ID, ERC-721). Soulbound: every transfer reverts, only
///      minting (from address(0)) is allowed. No admin minting: only the
///      holder themself can mint their own pass. Owner is set via constructor
///      so the contract can be deployed from a different (farming) wallet
///      than the curator wallet. No funds are ever accepted.
interface IAgentID {
    function balanceOf(address account) external view returns (uint256);
}

contract MintRadarPass is ERC721, Ownable {
    /// @notice SPACE ID Agent ID contract on BNB Chain (ERC-721, non-transferable).
    address public constant AGENT_ID = 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F;

    uint256 private _nextTokenId = 1;
    mapping(address => uint256) private _tokenIdOf;

    event PassMinted(address indexed to, uint256 indexed tokenId);

    error NotAgentHolder();
    error AlreadyMinted();
    error Soulbound();

    /// @param initialOwner Curator wallet (the main wallet holding Agent ID angeltcg.ai).
    constructor(address initialOwner) ERC721("MintRadar Pass", "MRP") Ownable(initialOwner) {}

    /// @notice Mint your free pass. One per address, Agent ID holders only.
    function mint() external {
        if (!isAgentHolder(msg.sender)) revert NotAgentHolder();
        if (_tokenIdOf[msg.sender] != 0) revert AlreadyMinted();

        uint256 tokenId = _nextTokenId++;
        _tokenIdOf[msg.sender] = tokenId;
        _safeMint(msg.sender, tokenId);
        emit PassMinted(msg.sender, tokenId);
    }

    /// @notice Whether an address already minted a pass.
    function hasMinted(address account) external view returns (bool) {
        return _tokenIdOf[account] != 0;
    }

    /// @notice Total passes minted.
    function totalMinted() external view returns (uint256) {
        return _nextTokenId - 1;
    }

    /// @notice Token id owned by an address (0 if none).
    function tokenIdOf(address account) external view returns (uint256) {
        return _tokenIdOf[account];
    }

    /// @notice Whether an address holds an Agent ID (balanceOf > 0).
    function isAgentHolder(address account) public view returns (bool) {
        return IAgentID(AGENT_ID).balanceOf(account) > 0;
    }

    /// @dev Soulbound: only minting (from address(0)) is allowed; all
    ///      transfers and burns revert.
    function _update(address to, uint256 tokenId, address auth) internal override returns (address) {
        address from = _ownerOf(tokenId);
        if (from != address(0)) revert Soulbound();
        return super._update(to, tokenId, auth);
    }
}
