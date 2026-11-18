// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title MintRadarRegistry
/// @notice On-chain registry of vetted free mints for the Binance Agent ID Hackathon.
/// @dev Only Agent ID holders (SPACE ID Agent ID, ERC-721) can submit mints or
///      attest that they claimed one. The owner (curator) verifies or rejects
///      submissions. No funds are ever accepted: no payable functions, no token
///      transfers. Owner is set via constructor so the contract can be deployed
///      from a different (farming) wallet than the curator wallet.
interface IAgentID {
    function balanceOf(address account) external view returns (uint256);
}

contract MintRadarRegistry is Ownable {
    /// @notice SPACE ID Agent ID contract on BNB Chain (ERC-721, non-transferable).
    address public constant AGENT_ID = 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F;

    uint8 public constant PENDING = 0;
    uint8 public constant VERIFIED = 1;
    uint8 public constant REJECTED = 2;

    struct MintEntry {
        address mintContract;
        string name;
        uint8 chainId;
        string infoURI;
        address submitter;
        uint8 status;
        uint256 attestations;
        uint256 createdAt;
    }

    MintEntry[] private _entries;
    mapping(uint256 => mapping(address => bool)) private _attested;

    event MintSubmitted(uint256 indexed id, address indexed submitter, address mintContract);
    event MintAttested(uint256 indexed id, address indexed attester);
    event MintVerified(uint256 indexed id);
    event MintRejected(uint256 indexed id);

    error NotAgentHolder();
    error ZeroAddress();
    error EmptyName();
    error InvalidMintId();
    error AlreadyAttested();
    error NotPending();

    /// @param initialOwner Curator wallet (the main wallet holding Agent ID angeltcg.ai).
    constructor(address initialOwner) Ownable(initialOwner) {}

    modifier onlyAgentHolder() {
        if (!isAgentHolder(msg.sender)) revert NotAgentHolder();
        _;
    }

    /// @notice Submit a free mint for the registry. Only Agent ID holders.
    /// @return id The id of the newly created entry.
    function submitMint(address mintContract, string calldata name, uint8 chainId, string calldata infoURI)
        external
        onlyAgentHolder
        returns (uint256 id)
    {
        if (mintContract == address(0)) revert ZeroAddress();
        if (bytes(name).length == 0) revert EmptyName();

        id = _entries.length;
        _entries.push(
            MintEntry({
                mintContract: mintContract,
                name: name,
                chainId: chainId,
                infoURI: infoURI,
                submitter: msg.sender,
                status: PENDING,
                attestations: 0,
                createdAt: block.timestamp
            })
        );
        emit MintSubmitted(id, msg.sender, mintContract);
    }

    /// @notice Attest that you claimed this mint. One attestation per Agent ID per mint.
    function attestMint(uint256 mintId) external onlyAgentHolder {
        if (mintId >= _entries.length) revert InvalidMintId();
        if (_attested[mintId][msg.sender]) revert AlreadyAttested();

        _attested[mintId][msg.sender] = true;
        _entries[mintId].attestations += 1;
        emit MintAttested(mintId, msg.sender);
    }

    /// @notice Curator marks a pending entry as vetted.
    function verifyMint(uint256 mintId) external onlyOwner {
        if (mintId >= _entries.length) revert InvalidMintId();
        if (_entries[mintId].status != PENDING) revert NotPending();

        _entries[mintId].status = VERIFIED;
        emit MintVerified(mintId);
    }

    /// @notice Curator rejects a pending entry.
    function rejectMint(uint256 mintId) external onlyOwner {
        if (mintId >= _entries.length) revert InvalidMintId();
        if (_entries[mintId].status != PENDING) revert NotPending();

        _entries[mintId].status = REJECTED;
        emit MintRejected(mintId);
    }

    /// @notice Total number of submitted mints.
    function mintCount() external view returns (uint256) {
        return _entries.length;
    }

    /// @notice Full entry for a mint id.
    function getMint(uint256 mintId) external view returns (MintEntry memory) {
        if (mintId >= _entries.length) revert InvalidMintId();
        return _entries[mintId];
    }

    /// @notice Number of attestations for a mint id.
    function attestationCount(uint256 mintId) external view returns (uint256) {
        if (mintId >= _entries.length) revert InvalidMintId();
        return _entries[mintId].attestations;
    }

    /// @notice Whether an address already attested a mint id.
    function hasAttested(uint256 mintId, address account) external view returns (bool) {
        if (mintId >= _entries.length) revert InvalidMintId();
        return _attested[mintId][account];
    }

    /// @notice Whether an address holds an Agent ID (balanceOf > 0).
    function isAgentHolder(address account) public view returns (bool) {
        return IAgentID(AGENT_ID).balanceOf(account) > 0;
    }
}
