// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {ERC20SygToken} from "../contracts/ERC20SygToken.sol";
import {PausableSygToken} from "../contracts/PausableSygToken.sol";
import {TestHelper, MockSygFactory} from "./TestHelper.sol";
import {ISygFactory} from "apps/tokenization/SygFactory/interfaces/ISygFactory.sol";

/**
 * @title TestableERC20SygToken
 * @notice Testable implementation of ERC20SygToken
 */
contract TestableERC20SygToken is ERC20SygToken, PausableSygToken {
    constructor(address _permissionManager) {
        _permissioned_init(_permissionManager);
    }

    function initializeERC20(
        string memory _name,
        string memory _symbol,
        uint8 _decimals
    ) external {
        _erc20_init(_name, _symbol, _decimals);
    }

    // Expose mint for testing setup
    function testMint(address _to, uint256 _amount) external {
        _mint(_to, _amount);
    }

}

contract ERC20SygTokenTest is TestHelper {
    TestableERC20SygToken public token;
    MockSygFactory public mockFactory;

    address constant USER1 = address(0x100);
    address constant USER2 = address(0x200);
    address constant NON_TOKEN_USER = address(0x300);

    function setUp() public {
        mockFactory = new MockSygFactory();
        token = new TestableERC20SygToken(address(mockFactory));
        token.initializeERC20("Test Token", "TST", 18);

        // Setup token info
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(token), groupIds, 0);

        // Set USER1 and USER2 as token users
        vm.prank(address(token));
        mockFactory.setTokenUser(USER1, 1, true);
        vm.prank(address(token));
        mockFactory.setTokenUser(USER2, 1, true);

        // Mint some tokens to USER1 for testing
        token.testMint(USER1, 1000 ether);
    }

    /* ======== TRANSFER TESTS ======== */

    function test_Transfer_SucceedsWhenRecipientIsTokenUser() public {
        vm.prank(USER1);
        bool success = token.transfer(USER2, 100 ether);
        
        assertTrue(success);
        assertEq(token.balanceOf(USER2), 100 ether);
        assertEq(token.balanceOf(USER1), 900 ether);
    }

    function test_Transfer_RevertsWhenRecipientNotTokenUser() public {
        vm.prank(USER1);
        vm.expectRevert(abi.encodeWithSelector(ERC20SygToken.NotTokenUser.selector, NON_TOKEN_USER));
        token.transfer(NON_TOKEN_USER, 100 ether);
    }

    function test_Transfer_RevertsWhenPaused() public {
        // Set USER1 as pauser
        vm.prank(address(token));
        mockFactory.setPauser(USER1, 1, true);

        // Pause the contract
        vm.prank(USER1);
        token.pause();

        // Try to transfer - should revert
        vm.prank(USER1);
        vm.expectRevert();
        token.transfer(USER2, 100 ether);
    }

    /* ======== TRANSFER_FROM TESTS ======== */

    function test_TransferFrom_SucceedsWhenBothAreTokenUsers() public {
        // USER1 approves USER2 to spend
        vm.prank(USER1);
        token.approve(USER2, 100 ether);

        // USER2 transfers from USER1 to themselves
        vm.prank(USER2);
        bool success = token.transferFrom(USER1, USER2, 100 ether);

        assertTrue(success);
        assertEq(token.balanceOf(USER2), 100 ether);
        assertEq(token.balanceOf(USER1), 900 ether);
    }

    function test_TransferFrom_RevertsWhenFromNotTokenUser() public {
        // Mint to NON_TOKEN_USER and approve
        token.testMint(NON_TOKEN_USER, 100 ether);
        
        vm.prank(NON_TOKEN_USER);
        token.approve(USER1, 100 ether);

        // Try to transfer from NON_TOKEN_USER - should revert
        vm.prank(USER1);
        vm.expectRevert(abi.encodeWithSelector(ERC20SygToken.NotTokenUser.selector, NON_TOKEN_USER));
        token.transferFrom(NON_TOKEN_USER, USER1, 100 ether);
    }

    function test_TransferFrom_RevertsWhenToNotTokenUser() public {
        // USER1 approves USER2
        vm.prank(USER1);
        token.approve(USER2, 100 ether);

        // Try to transfer to NON_TOKEN_USER - should revert
        vm.prank(USER2);
        vm.expectRevert(abi.encodeWithSelector(ERC20SygToken.NotTokenUser.selector, NON_TOKEN_USER));
        token.transferFrom(USER1, NON_TOKEN_USER, 100 ether);
    }

    function test_TransferFrom_RevertsWhenPaused() public {
        // USER1 approves USER2
        vm.prank(USER1);
        token.approve(USER2, 100 ether);

        // Set USER1 as pauser and pause
        vm.prank(address(token));
        mockFactory.setPauser(USER1, 1, true);
        
        vm.prank(USER1);
        token.pause();

        // Try to transfer - should revert
        vm.prank(USER2);
        vm.expectRevert();
        token.transferFrom(USER1, USER2, 100 ether);
    }

    /* ======== APPROVE TESTS ======== */

    function test_Approve_SucceedsWhenSpenderIsTokenUser() public {
        vm.prank(USER1);
        bool success = token.approve(USER2, 100 ether);

        assertTrue(success);
        assertEq(token.allowance(USER1, USER2), 100 ether);
    }

    function test_Approve_RevertsWhenPaused() public {
        // Set USER1 as pauser and pause
        vm.prank(address(token));
        mockFactory.setPauser(USER1, 1, true);
        
        vm.prank(USER1);
        token.pause();

        // Try to approve - should revert
        vm.prank(USER1);
        vm.expectRevert();
        token.approve(USER2, 100 ether);
    }

    /* ======== PERMIT TESTS ======== */

    function test_Permit_SucceedsWhenBothAreTokenUsers() public {
        // Generate permit signature
        uint256 ownerPrivateKey = 0xA11CE;
        address owner = vm.addr(ownerPrivateKey);
        
        // Set owner as token user and mint tokens
        vm.prank(address(token));
        mockFactory.setTokenUser(owner, 1, true);
        token.testMint(owner, 1000 ether);

        uint256 value = 100 ether;
        uint256 deadline = block.timestamp + 1 hours;
        uint256 nonce = token.nonces(owner);

        // Create permit digest
        bytes32 structHash = keccak256(
            abi.encode(
                keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                owner,
                USER1,
                value,
                nonce,
                deadline
            )
        );

        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                token.DOMAIN_SEPARATOR(),
                structHash
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, digest);

        // Execute permit
        token.permit(owner, USER1, value, deadline, v, r, s);

        // Verify allowance was set
        assertEq(token.allowance(owner, USER1), value);
    }

    function test_Permit_RevertsWhenOwnerNotTokenUser() public {
        uint256 ownerPrivateKey = 0xA11CE;
        address owner = vm.addr(ownerPrivateKey);
        
        // Don't set owner as token user
        token.testMint(owner, 1000 ether);

        uint256 value = 100 ether;
        uint256 deadline = block.timestamp + 1 hours;
        uint256 nonce = token.nonces(owner);

        bytes32 structHash = keccak256(
            abi.encode(
                keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                owner,
                USER1,
                value,
                nonce,
                deadline
            )
        );

        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                token.DOMAIN_SEPARATOR(),
                structHash
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, digest);

        // Should revert because owner is not token user
        vm.expectRevert(abi.encodeWithSelector(ERC20SygToken.NotTokenUser.selector, owner));
        token.permit(owner, USER1, value, deadline, v, r, s);
    }

    function test_Permit_RevertsWhenPaused() public {
        uint256 ownerPrivateKey = 0xA11CE;
        address owner = vm.addr(ownerPrivateKey);
        
        vm.prank(address(token));
        mockFactory.setTokenUser(owner, 1, true);
        token.testMint(owner, 1000 ether);

        // Set USER1 as pauser and pause
        vm.prank(address(token));
        mockFactory.setPauser(USER1, 1, true);
        
        vm.prank(USER1);
        token.pause();

        uint256 value = 100 ether;
        uint256 deadline = block.timestamp + 1 hours;
        uint256 nonce = token.nonces(owner);

        bytes32 structHash = keccak256(
            abi.encode(
                keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                owner,
                USER1,
                value,
                nonce,
                deadline
            )
        );

        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                token.DOMAIN_SEPARATOR(),
                structHash
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, digest);

        // Should revert because paused
        vm.expectRevert();
        token.permit(owner, USER1, value, deadline, v, r, s);
    }

    /* ======== MINT TESTS ======== */

    function test_Mint_SucceedsWhenRecipientIsTokenUser() public {
        // Set USER1 as minter
        vm.prank(address(token));
        mockFactory.setMinterBurner(USER1, 1, true);

        uint256 balanceBefore = token.balanceOf(USER2);

        vm.prank(USER1);
        token.mint(USER2, 100 ether);

        assertEq(token.balanceOf(USER2), balanceBefore + 100 ether);
    }

    function test_Mint_RevertsWhenRecipientNotTokenUser() public {
        // Set USER1 as minter
        vm.prank(address(token));
        mockFactory.setMinterBurner(USER1, 1, true);

        vm.prank(USER1);
        vm.expectRevert(abi.encodeWithSelector(ERC20SygToken.NotTokenUser.selector, NON_TOKEN_USER));
        token.mint(NON_TOKEN_USER, 100 ether);
    }

    function test_Mint_RevertsWhenPaused() public {
        // Set USER1 as minter and pauser
        vm.prank(address(token));
        mockFactory.setMinterBurner(USER1, 1, true);
        vm.prank(address(token));
        mockFactory.setPauser(USER1, 1, true);

        // Pause
        vm.prank(USER1);
        token.pause();

        // Try to mint - should revert
        vm.prank(USER1);
        vm.expectRevert();
        token.mint(USER2, 100 ether);
    }

    /* ======== BURN TESTS ======== */

    function test_Burn_SucceedsWhenTargetIsTokenUser() public {
        // Set USER1 as burner
        vm.prank(address(token));
        mockFactory.setMinterBurner(USER1, 1, true);

        uint256 balanceBefore = token.balanceOf(USER1);

        vm.prank(USER1);
        token.burn(USER1, 100 ether);

        assertEq(token.balanceOf(USER1), balanceBefore - 100 ether);
    }

    function test_Burn_RevertsWhenTargetNotTokenUser() public {
        // Set USER1 as burner
        vm.prank(address(token));
        mockFactory.setMinterBurner(USER1, 1, true);

        // Mint to NON_TOKEN_USER
        token.testMint(NON_TOKEN_USER, 100 ether);

        vm.prank(USER1);
        vm.expectRevert(abi.encodeWithSelector(ERC20SygToken.NotTokenUser.selector, NON_TOKEN_USER));
        token.burn(NON_TOKEN_USER, 100 ether);
    }

    function test_Burn_RevertsWhenPaused() public {
        // Set USER1 as burner and pauser
        vm.prank(address(token));
        mockFactory.setMinterBurner(USER1, 1, true);
        vm.prank(address(token));
        mockFactory.setPauser(USER1, 1, true);

        // Pause
        vm.prank(USER1);
        token.pause();

        // Try to burn - should revert
        vm.prank(USER1);
        vm.expectRevert();
        token.burn(USER1, 100 ether);
    }
}
