// SPDX-License-Identifier: AGPL-3.0-only
pragma solidity >=0.8.0;

import "forge-std/Test.sol";
import "../ERC20.sol";
import "../mocks/ERC20Mock.sol";

/**
 * @title ERC20Test
 * @notice Test suite for ERC20 functionality
 */
contract ERC20Test is Test {
    // Test contracts and accounts
    ERC20Mock public token;
    address public owner;
    address public user1;
    address public user2;
    
    // Constants
    uint256 public initialSupplyTokens = 1000000;
    uint256 public initialSupply;
    
    function setUp() public {
        owner = address(this);
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        
        initialSupply = initialSupplyTokens * 10**18;
        token = new ERC20Mock("Test Token", "TEST", 18);
        token.mint(owner, initialSupply);
    }
    
    function testInitialization() public view {
        assertEq(token.name(), "Test Token");
        assertEq(token.symbol(), "TEST");
        assertEq(token.decimals(), 18);
        assertEq(token.totalSupply(), initialSupply);
        assertEq(token.balanceOf(owner), initialSupply);
    }
    
    function testTransfer() public {
        uint256 transferAmountTokens = 1000;
        uint256 transferAmount = transferAmountTokens * 10**18;
        
        // Test successful transfer
        bool success = token.transfer(user1, transferAmount);
        
        assertTrue(success);
        assertEq(token.balanceOf(owner), initialSupply - transferAmount);
        assertEq(token.balanceOf(user1), transferAmount);
    }
    
    function testTransferInsufficientBalance() public {
        uint256 excessiveAmount = initialSupply + 1;
        
        // Test transfer with insufficient balance
        vm.expectRevert();
        token.transfer(user1, excessiveAmount);
    }
    
    function testApprove() public {
        uint256 approvalAmountTokens = 5000;
        uint256 approvalAmount = approvalAmountTokens * 10**18;
        
        bool success = token.approve(user1, approvalAmount);
        
        assertTrue(success);
        assertEq(token.allowance(owner, user1), approvalAmount);
    }
    
    function testTransferFrom() public {
        uint256 approvalAmountTokens = 5000;
        uint256 approvalAmount = approvalAmountTokens * 10**18;
        uint256 transferAmountTokens = 1000;
        uint256 transferAmount = transferAmountTokens * 10**18;
        
        // Approve user1 to spend tokens
        token.approve(user1, approvalAmount);
        
        // Execute transferFrom as user1
        vm.prank(user1);
        bool success = token.transferFrom(owner, user2, transferAmount);
        
        assertTrue(success);
        assertEq(token.balanceOf(owner), initialSupply - transferAmount);
        assertEq(token.balanceOf(user2), transferAmount);
        assertEq(token.allowance(owner, user1), approvalAmount - transferAmount);
    }
    
    function testTransferFromInsufficientAllowance() public {
        uint256 approvalAmountTokens = 500;
        uint256 approvalAmount = approvalAmountTokens * 10**18;
        uint256 transferAmountTokens = 1000;
        uint256 transferAmount = transferAmountTokens * 10**18;
        
        // Approve user1 to spend tokens, but less than transferAmount
        token.approve(user1, approvalAmount);
        
        // Attempt transferFrom with insufficient allowance
        vm.prank(user1);
        vm.expectRevert();
        token.transferFrom(owner, user2, transferAmount);
    }
    
    function testTransferFromWithMaxAllowance() public {
        uint256 transferAmountTokens = 1000;
        uint256 transferAmount = transferAmountTokens * 10**18;
        
        // Approve user1 with maximum allowance
        token.approve(user1, type(uint256).max);
        
        // Execute transferFrom as user1
        vm.prank(user1);
        token.transferFrom(owner, user2, transferAmount);
        
        // Allowance should remain unchanged with max approval
        assertEq(token.allowance(owner, user1), type(uint256).max);
    }
    
    function testMintAndBurn() public {
        uint256 mintAmountTokens = 5000;
        uint256 mintAmount = mintAmountTokens * 10**18;
        uint256 burnAmountTokens = 2000;
        uint256 burnAmount = burnAmountTokens * 10**18;
        
        // Test minting
        token.mint(user1, mintAmount);
        assertEq(token.balanceOf(user1), mintAmount);
        assertEq(token.totalSupply(), initialSupply + mintAmount);
        
        // Test burning
        token.burn(user1, burnAmount);
        assertEq(token.balanceOf(user1), mintAmount - burnAmount);
        assertEq(token.totalSupply(), initialSupply + mintAmount - burnAmount);
    }
    
    function testBurnExceedingBalance() public {
        uint256 mintAmountTokens = 1000;
        uint256 mintAmount = mintAmountTokens * 10**18;
        uint256 burnAmountTokens = 2000;
        uint256 burnAmount = burnAmountTokens * 10**18;
        
        token.mint(user1, mintAmount);
        
        // Attempt to burn more than balance
        vm.expectRevert();
        token.burn(user1, burnAmount);
    }
    
    function testPermit() public {
        uint256 ownerPrivateKey = 0xA11CE;
        address signer = vm.addr(ownerPrivateKey);
        
        // Mint tokens to the signer for testing
        token.mint(signer, 1000 * 10**18);
        
        uint256 permitAmountTokens = 100;
        uint256 permitAmount = permitAmountTokens * 10**18;
        uint256 deadline = block.timestamp + 1 hours;
        
        // Create permit signature
        bytes32 domainSeparator = token.DOMAIN_SEPARATOR();
        bytes32 permitHash = keccak256(
            abi.encodePacked(
                "\x19\x01",
                domainSeparator,
                keccak256(
                    abi.encode(
                        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                        signer,
                        user1,
                        permitAmount,
                        token.nonces(signer),
                        deadline
                    )
                )
            )
        );
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, permitHash);
        
        // Execute permit
        token.permit(signer, user1, permitAmount, deadline, v, r, s);
        
        // Verify allowance was set correctly
        assertEq(token.allowance(signer, user1), permitAmount);
        
        // Verify nonce was incremented
        assertEq(token.nonces(signer), 1);
        
        // Verify transferFrom works with the new allowance
        vm.prank(user1);
        bool success = token.transferFrom(signer, user2, permitAmount);
        assertTrue(success);
        assertEq(token.balanceOf(user2), permitAmount);
    }
    
    function testPermitWithExpiredDeadline() public {
        uint256 ownerPrivateKey = 0xA11CE;
        address signer = vm.addr(ownerPrivateKey);
        
        uint256 permitAmount = 100 * 10**18;
        uint256 deadline = 10000;
        vm.warp(deadline + 1 hours);
        
        // Create permit signature
        bytes32 domainSeparator = token.DOMAIN_SEPARATOR();
        bytes32 permitHash = keccak256(
            abi.encodePacked(
                "\x19\x01",
                domainSeparator,
                keccak256(
                    abi.encode(
                        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                        signer,
                        user1,
                        permitAmount,
                        token.nonces(signer),
                        deadline
                    )
                )
            )
        );
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, permitHash);
        
        // Execute permit with expired deadline should fail
        vm.expectRevert(abi.encodeWithSelector(PermitDeadlineExpired.selector));
        token.permit(signer, user1, permitAmount, deadline, v, r, s);
    }
    
    function testPermitWithInvalidSignature() public {
        uint256 ownerPrivateKey = 0xA11CE;
        address signer = vm.addr(ownerPrivateKey);
        
        // Mint tokens to the signer for testing
        token.mint(signer, 1000 * 10**18);
        
        uint256 permitAmount = 100 * 10**18;
        uint256 deadline = block.timestamp + 1 hours;
        
        // Create an invalid signature (using incorrect v, r, s values)
        // This will result in ecrecover returning address(0)
        uint8 v = 27;
        bytes32 r = bytes32(uint256(1));
        bytes32 s = bytes32(uint256(2));
        
        // Execute permit with invalid signature should fail with InvalidSigner
        vm.expectRevert(abi.encodeWithSelector(InvalidSigner.selector));
        token.permit(signer, user1, permitAmount, deadline, v, r, s);
    }

    function testPermitWithWrongSigner() public {
        uint256 ownerPrivateKey = 0xA11CE;
        uint256 wrongPrivateKey = 0xB0B;
        address signer = vm.addr(ownerPrivateKey);
        
        // Mint tokens to the signer for testing
        token.mint(signer, 1000 * 10**18);
        
        uint256 permitAmount = 100 * 10**18;
        uint256 deadline = block.timestamp + 1 hours;
        
        // Create permit signature with correct format but wrong signer
        bytes32 domainSeparator = token.DOMAIN_SEPARATOR();
        bytes32 permitHash = keccak256(
            abi.encodePacked(
                "\x19\x01",
                domainSeparator,
                keccak256(
                    abi.encode(
                        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                        signer,
                        user1,
                        permitAmount,
                        token.nonces(signer),
                        deadline
                    )
                )
            )
        );
        
        // Sign with wrong private key
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(wrongPrivateKey, permitHash);
        
        // Execute permit with wrong signer should fail with InvalidSigner
        vm.expectRevert(abi.encodeWithSelector(InvalidSigner.selector));
        token.permit(signer, user1, permitAmount, deadline, v, r, s);
    }
    
    function testDomainSeparator() public {
        bytes32 initialDomainSeparator = token.DOMAIN_SEPARATOR();

        // Verify domain separator calculation
        bytes32 expectedDomainSeparator = keccak256(
            abi.encode(
                keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
                keccak256(bytes(token.name())),
                keccak256("1"),
                block.chainid,
                address(token)
            )
        );
        assertEq(initialDomainSeparator, expectedDomainSeparator);

        // Test domain separator on different chain
        vm.chainId(999);
        bytes32 newDomainSeparator = token.DOMAIN_SEPARATOR();
        assertFalse(newDomainSeparator == initialDomainSeparator);
    }

    function testTransferToZeroAddress() public {
        uint256 transferAmount = 1000 * 10**18;

        vm.expectRevert(abi.encodeWithSelector(ZeroAddress.selector));
        token.transfer(address(0), transferAmount);
    }

    function testTransferFromZeroAddress() public {
        uint256 transferAmount = 1000 * 10**18;

        // Approve user1
        token.approve(user1, transferAmount);

        // Attempt to transfer from zero address
        vm.prank(user1);
        vm.expectRevert();
        token.transferFrom(address(0), user2, transferAmount);
    }

    function testTransferFromToZeroAddress() public {
        uint256 transferAmount = 1000 * 10**18;

        // Approve user1
        token.approve(user1, transferAmount);

        // Attempt to transfer to zero address
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(ZeroAddress.selector));
        token.transferFrom(owner, address(0), transferAmount);
    }

    function testApproveZeroAddressSpender() public {
        uint256 approvalAmount = 5000 * 10**18;

        vm.expectRevert(abi.encodeWithSelector(ZeroAddress.selector));
        token.approve(address(0), approvalAmount);
    }
}
