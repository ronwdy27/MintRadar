// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {MintRadarPass} from "../src/MintRadarPass.sol";
import {MockAgentID} from "./MintRadarRegistry.t.sol";

contract MintRadarPassTest is Test {
    address public constant AGENT_ID = 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F;

    MintRadarPass public pass;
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
        pass = new MintRadarPass(owner);
    }

    // --- owner via constructor ---

    function test_OwnerIsInitialOwnerNotDeployer() public view {
        assertEq(pass.owner(), owner);
        assertTrue(pass.owner() != address(this));
    }

    function test_ConstructorZeroOwnerReverts() public {
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableInvalidOwner.selector, address(0)));
        new MintRadarPass(address(0));
    }

    function test_NameAndSymbol() public view {
        assertEq(pass.name(), "MintRadar Pass");
        assertEq(pass.symbol(), "MRP");
    }

    // --- mint ---

    function test_MintByNonHolderReverts() public {
        vm.prank(nonHolder);
        vm.expectRevert(MintRadarPass.NotAgentHolder.selector);
        pass.mint();
    }

    function test_MintByHolder() public {
        vm.prank(holder1);
        pass.mint();

        assertEq(pass.totalMinted(), 1);
        assertEq(pass.tokenIdOf(holder1), 1);
        assertTrue(pass.hasMinted(holder1));
        assertEq(pass.ownerOf(1), holder1);
        assertEq(pass.balanceOf(holder1), 1);
    }

    function test_MintSecondHolderGetsTokenIdTwo() public {
        vm.prank(holder1);
        pass.mint();
        vm.prank(holder2);
        pass.mint();

        assertEq(pass.tokenIdOf(holder2), 2);
        assertEq(pass.totalMinted(), 2);
    }

    function test_SecondMintBySameAddressReverts() public {
        vm.prank(holder1);
        pass.mint();
        vm.prank(holder1);
        vm.expectRevert(MintRadarPass.AlreadyMinted.selector);
        pass.mint();
    }

    function test_MintEmitsEvent() public {
        vm.prank(holder1);
        vm.expectEmit(true, true, false, true);
        emit MintRadarPass.PassMinted(holder1, 1);
        pass.mint();
    }

    // --- soulbound ---

    function test_TransferFromReverts() public {
        vm.prank(holder1);
        pass.mint();

        vm.prank(holder1);
        vm.expectRevert(MintRadarPass.Soulbound.selector);
        pass.transferFrom(holder1, holder2, 1);
    }

    function test_SafeTransferFromReverts() public {
        vm.prank(holder1);
        pass.mint();

        vm.prank(holder1);
        vm.expectRevert(MintRadarPass.Soulbound.selector);
        pass.safeTransferFrom(holder1, holder2, 1);
    }

    function test_TransferByApprovedOperatorReverts() public {
        vm.prank(holder1);
        pass.mint();

        // Even a fully approved operator cannot move the token.
        vm.prank(holder1);
        pass.setApprovalForAll(holder2, true);

        vm.prank(holder2);
        vm.expectRevert(MintRadarPass.Soulbound.selector);
        pass.transferFrom(holder1, nonHolder, 1);
    }

    // --- views ---

    function test_ViewsBeforeMint() public view {
        assertEq(pass.totalMinted(), 0);
        assertFalse(pass.hasMinted(holder1));
        assertEq(pass.tokenIdOf(holder1), 0);
        assertFalse(pass.isAgentHolder(nonHolder));
        assertTrue(pass.isAgentHolder(holder1));
    }

    function test_ViewsAfterMint() public {
        vm.prank(holder1);
        pass.mint();

        assertEq(pass.totalMinted(), 1);
        assertTrue(pass.hasMinted(holder1));
        assertEq(pass.tokenIdOf(holder1), 1);
        assertFalse(pass.hasMinted(holder2));
        assertEq(pass.tokenIdOf(holder2), 0);
    }
}
