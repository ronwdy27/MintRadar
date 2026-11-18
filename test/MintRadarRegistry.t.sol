// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {MintRadarRegistry} from "../src/MintRadarRegistry.sol";

/// @notice Minimal mock of the SPACE ID Agent ID ERC-721: only balanceOf,
///         with balances settable by the test. In setUp the mock's runtime
///         code is etched onto the real Agent ID address so the production
///         contracts (which hardcode that address) can be tested without
///         ever calling the real contract.
contract MockAgentID {
    mapping(address => uint256) private _balances;

    function setBalance(address account, uint256 amount) external {
        _balances[account] = amount;
    }

    function balanceOf(address account) external view returns (uint256) {
        return _balances[account];
    }
}

contract MintRadarRegistryTest is Test {
    address public constant AGENT_ID = 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F;

    MintRadarRegistry public registry;
    address public owner; // initialOwner, deliberately != deployer (this test contract)
    address public holder1;
    address public holder2;
    address public nonHolder;

    function setUp() public {
        owner = makeAddr("owner");
        holder1 = makeAddr("holder1");
        holder2 = makeAddr("holder2");
        nonHolder = makeAddr("nonHolder");

        // Place the mock's code at the real Agent ID address.
        MockAgentID mock = new MockAgentID();
        vm.etch(AGENT_ID, address(mock).code);

        MockAgentID(AGENT_ID).setBalance(holder1, 1);
        MockAgentID(AGENT_ID).setBalance(holder2, 1);
        MockAgentID(AGENT_ID).setBalance(nonHolder, 0);

        // Deployer is this test contract; owner must be `owner`, not deployer.
        registry = new MintRadarRegistry(owner);
    }

    function _submitAs(address who) internal returns (uint256) {
        vm.prank(who);
        return registry.submitMint(0x1111111111111111111111111111111111111111, "Test Mint", 56, "ipfs://test");
    }

    // --- owner via constructor ---

    function test_OwnerIsInitialOwnerNotDeployer() public view {
        assertEq(registry.owner(), owner);
        assertTrue(registry.owner() != address(this));
    }

    function test_ConstructorZeroOwnerReverts() public {
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableInvalidOwner.selector, address(0)));
        new MintRadarRegistry(address(0));
    }

    // --- submitMint ---

    function test_SubmitByNonHolderReverts() public {
        vm.prank(nonHolder);
        vm.expectRevert(MintRadarRegistry.NotAgentHolder.selector);
        registry.submitMint(0x1111111111111111111111111111111111111111, "Test Mint", 56, "ipfs://test");
    }

    function test_SubmitByHolderStoresFields() public {
        uint256 id = _submitAs(holder1);
        assertEq(id, 0);

        MintRadarRegistry.MintEntry memory e = registry.getMint(0);
        assertEq(e.mintContract, 0x1111111111111111111111111111111111111111);
        assertEq(e.name, "Test Mint");
        assertEq(e.chainId, 56);
        assertEq(e.infoURI, "ipfs://test");
        assertEq(e.submitter, holder1);
        assertEq(e.status, registry.PENDING());
        assertEq(e.attestations, 0);
        assertGt(e.createdAt, 0);
        assertEq(registry.mintCount(), 1);
    }

    function test_SubmitSecondMintGetsIdOne() public {
        _submitAs(holder1);
        uint256 id = _submitAs(holder2);
        assertEq(id, 1);
        assertEq(registry.mintCount(), 2);
    }

    function test_SubmitZeroAddressReverts() public {
        vm.prank(holder1);
        vm.expectRevert(MintRadarRegistry.ZeroAddress.selector);
        registry.submitMint(address(0), "Test Mint", 56, "");
    }

    function test_SubmitEmptyNameReverts() public {
        vm.prank(holder1);
        vm.expectRevert(MintRadarRegistry.EmptyName.selector);
        registry.submitMint(0x1111111111111111111111111111111111111111, "", 56, "");
    }

    function test_SubmitEmitsEvent() public {
        vm.prank(holder1);
        vm.expectEmit(true, true, false, true);
        emit MintRadarRegistry.MintSubmitted(0, holder1, 0x1111111111111111111111111111111111111111);
        registry.submitMint(0x1111111111111111111111111111111111111111, "Test Mint", 56, "");
    }

    // --- attestMint ---

    function test_AttestIncrementsCount() public {
        _submitAs(holder1);
        vm.prank(holder1);
        registry.attestMint(0);
        vm.prank(holder2);
        registry.attestMint(0);

        assertEq(registry.attestationCount(0), 2);
        assertTrue(registry.hasAttested(0, holder1));
        assertTrue(registry.hasAttested(0, holder2));
        assertFalse(registry.hasAttested(0, nonHolder));
    }

    function test_AttestTwiceReverts() public {
        _submitAs(holder1);
        vm.prank(holder1);
        registry.attestMint(0);
        vm.prank(holder1);
        vm.expectRevert(MintRadarRegistry.AlreadyAttested.selector);
        registry.attestMint(0);
    }

    function test_AttestByNonHolderReverts() public {
        _submitAs(holder1);
        vm.prank(nonHolder);
        vm.expectRevert(MintRadarRegistry.NotAgentHolder.selector);
        registry.attestMint(0);
    }

    function test_AttestInvalidIdReverts() public {
        vm.prank(holder1);
        vm.expectRevert(MintRadarRegistry.InvalidMintId.selector);
        registry.attestMint(99);
    }

    function test_AttestEmitsEvent() public {
        _submitAs(holder1);
        vm.prank(holder2);
        vm.expectEmit(true, true, false, true);
        emit MintRadarRegistry.MintAttested(0, holder2);
        registry.attestMint(0);
    }

    // --- verifyMint / rejectMint ---

    function test_VerifyOnlyOwner() public {
        _submitAs(holder1);
        // deployer (this test contract) is NOT the owner
        vm.expectRevert(
            abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, address(this))
        );
        registry.verifyMint(0);

        vm.prank(owner);
        registry.verifyMint(0);
        assertEq(registry.getMint(0).status, registry.VERIFIED());
    }

    function test_RejectOnlyOwner() public {
        _submitAs(holder1);
        vm.expectRevert(
            abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, address(this))
        );
        registry.rejectMint(0);

        vm.prank(owner);
        registry.rejectMint(0);
        assertEq(registry.getMint(0).status, registry.REJECTED());
    }

    function test_VerifyNonPendingReverts() public {
        _submitAs(holder1);
        vm.prank(owner);
        registry.verifyMint(0);
        vm.prank(owner);
        vm.expectRevert(MintRadarRegistry.NotPending.selector);
        registry.verifyMint(0);
    }

    function test_RejectAfterVerifyReverts() public {
        _submitAs(holder1);
        vm.prank(owner);
        registry.verifyMint(0);
        vm.prank(owner);
        vm.expectRevert(MintRadarRegistry.NotPending.selector);
        registry.rejectMint(0);
    }

    function test_VerifyAfterRejectReverts() public {
        _submitAs(holder1);
        vm.prank(owner);
        registry.rejectMint(0);
        vm.prank(owner);
        vm.expectRevert(MintRadarRegistry.NotPending.selector);
        registry.verifyMint(0);
    }

    function test_VerifyInvalidIdReverts() public {
        vm.prank(owner);
        vm.expectRevert(MintRadarRegistry.InvalidMintId.selector);
        registry.verifyMint(99);
    }

    // --- views ---

    function test_Views() public {
        assertEq(registry.mintCount(), 0);
        assertFalse(registry.isAgentHolder(nonHolder));
        assertTrue(registry.isAgentHolder(holder1));

        _submitAs(holder1);
        assertEq(registry.mintCount(), 1);
        assertEq(registry.attestationCount(0), 0);
        assertFalse(registry.hasAttested(0, holder1));

        vm.prank(holder1);
        registry.attestMint(0);
        assertEq(registry.attestationCount(0), 1);
        assertTrue(registry.hasAttested(0, holder1));
    }

    function test_GetMintInvalidIdReverts() public {
        vm.expectRevert(MintRadarRegistry.InvalidMintId.selector);
        registry.getMint(0);
    }
}
