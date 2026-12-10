// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {SygToken} from "../contracts/SygToken.sol";
import {TestHelper, MockSygFactory} from "./TestHelper.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";
import {IERC20} from "libs/ERC20/interfaces/IERC20.sol";
import {FundRecoveryCore} from "libs/FundRecovery/FundRecoveryCore.sol";

/**
 * @title MockERC20
 * @notice Simple ERC20 token for testing fund recovery
 */
contract MockERC20 is IERC20 {
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    mapping(address => uint256) private _nonces;
    uint256 private _totalSupply;
    string private _name;
    string private _symbol;

    constructor(string memory name_, string memory symbol_) {
        _name = name_;
        _symbol = symbol_;
    }

    function name() external view returns (string memory) {
        return _name;
    }

    function symbol() external view returns (string memory) {
        return _symbol;
    }

    function decimals() external pure returns (uint8) {
        return 18;
    }

    function totalSupply() external view returns (uint256) {
        return _totalSupply;
    }

    function balanceOf(address account) external view returns (uint256) {
        return _balances[account];
    }

    function transfer(address to, uint256 amount) external virtual returns (bool) {
        _balances[msg.sender] -= amount;
        _balances[to] += amount;
        return true;
    }

    function allowance(address owner, address spender) external view returns (uint256) {
        return _allowances[owner][spender];
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        _allowances[msg.sender][spender] = amount;
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        _allowances[from][msg.sender] -= amount;
        _balances[from] -= amount;
        _balances[to] += amount;
        return true;
    }

    function nonces(address _owner) external view returns (uint256) {
        return _nonces[_owner];
    }

    function permit(address, address, uint256, uint256, uint8, bytes32, bytes32) external pure {
        // Mock implementation - not needed for fund recovery tests
        revert("Not implemented");
    }

    function mint(address to, uint256 amount) external {
        _balances[to] += amount;
        _totalSupply += amount;
    }
}

/**
 * @title MockFailingERC20
 * @notice ERC20 token that fails on transfer for testing error handling
 */
contract MockFailingERC20 is IERC20 {
    function name() external pure returns (string memory) {
        return "Failing Token";
    }

    function symbol() external pure returns (string memory) {
        return "FAIL";
    }

    function decimals() external pure returns (uint8) {
        return 18;
    }

    function totalSupply() external pure returns (uint256) {
        return 0;
    }

    function balanceOf(address) external pure returns (uint256) {
        return 0;
    }

    function transfer(address, uint256) external pure returns (bool) {
        return false; // Always fail
    }

    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }

    function approve(address, uint256) external pure returns (bool) {
        return false;
    }

    function transferFrom(address, address, uint256) external pure returns (bool) {
        return false;
    }

    function nonces(address) external pure returns (uint256) {
        return 0;
    }

    function permit(address, address, uint256, uint256, uint8, bytes32, bytes32) external pure {
        revert("Not implemented");
    }
}

/**
 * @title MockRevertingERC20
 * @notice ERC20 token that reverts on transfer (e.g., paused token, blacklist)
 */
contract MockRevertingERC20 is MockERC20 {
    constructor() MockERC20("Reverting", "REVERT") {}

    function transfer(address, uint256) external pure override returns (bool) {
        revert("Token is paused");
    }
}

/**
 * @title MockERC20NoReturn
 * @notice Mock ERC20 token that doesn't return a value on transfer (non-standard)
 * @dev Some tokens like USDT don't return a bool value
 */
contract MockERC20NoReturn {
    mapping(address => uint256) private _balances;

    function mint(address _to, uint256 _amount) external {
        _balances[_to] += _amount;
    }

    function balanceOf(address _account) external view returns (uint256) {
        return _balances[_account];
    }

    // Non-standard transfer that doesn't return bool
    function transfer(address _to, uint256 _value) external {
        _balances[msg.sender] -= _value;
        _balances[_to] += _value;
    }
}

/**
 * @title MockERC20FeeOnTransfer
 * @notice Mock ERC20 token that deducts a fee on transfer for testing
 * @dev Implements a 10% fee on all transfers
 */
contract MockERC20FeeOnTransfer {
    mapping(address => uint256) private _balances;
    uint256 private _totalSupply;
    uint256 public constant FEE_PERCENTAGE = 10; // 10% fee

    event Transfer(address indexed from, address indexed to, uint256 value);

    constructor() {}

    function balanceOf(address _account) external view returns (uint256) {
        return _balances[_account];
    }

    function transfer(address _to, uint256 _value) external returns (bool) {
        uint256 _fee = (_value * FEE_PERCENTAGE) / 100;
        uint256 _amountAfterFee = _value - _fee;

        // Deduct full amount from sender
        _balances[msg.sender] -= _value;

        // Credit recipient with amount after fee
        _balances[_to] += _amountAfterFee;

        // Fee is effectively burned (not sent anywhere)

        emit Transfer(msg.sender, _to, _amountAfterFee);
        return true;
    }

    function mint(address _to, uint256 _amount) external {
        _balances[_to] += _amount;
        _totalSupply += _amount;
        emit Transfer(address(0), _to, _amount);
    }
}

contract SygTokenFunctionsTest is TestHelper {
    SygToken public sygToken;
    MockSygFactory public mockFactory;
    MockERC20 public mockToken;
    MockFailingERC20 public failingToken;
    MockRevertingERC20 public revertingToken;
    MockERC20NoReturn public noReturnToken;
    MockERC20FeeOnTransfer public feeToken;
    address public operator;
    address public minter;
    address public user1;
    address public user2;

    receive() external payable {}

    function setUp() public {
        mockFactory = new MockSygFactory();
        operator = address(0x999);
        minter = address(0x888);
        user1 = address(0x111);
        user2 = address(0x222);

        // Deploy implementation
        SygToken implementation = new SygToken();

        // Prepare initialization data
        bytes memory initData = abi.encodeWithSelector(
            SygToken.initialize.selector,
            "Test Token",
            "TST",
            18,
            "https://example.com/token",
            address(mockFactory)
        );

        // Deploy proxy with initialization
        UUPSProxy proxy = new UUPSProxy(address(implementation), initData);
        sygToken = SygToken(address(proxy));

        // Setup token info and roles
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(sygToken), groupIds, 0);

        // Setup roles
        vm.prank(address(sygToken));
        mockFactory.setOperator(operator, 1, true);
        
        vm.prank(address(sygToken));
        mockFactory.setMinterBurner(minter, 1, true);
        
        vm.prank(address(sygToken));
        mockFactory.setTokenUser(user1, 1, true);
        
        vm.prank(address(sygToken));
        mockFactory.setTokenUser(user2, 1, true);

        // Deploy mock ERC20 tokens
        mockToken = new MockERC20("Mock Token", "MOCK");
        failingToken = new MockFailingERC20();
        revertingToken = new MockRevertingERC20();
        noReturnToken = new MockERC20NoReturn();
        feeToken = new MockERC20FeeOnTransfer();

        // Fund test contract with ETH
        vm.deal(address(this), 100 ether);
    }

    /* ======== FORCED TRANSFER TESTS ======== */

    function test_ForcedTransfer_SucceedsWithAuthorizedCaller() public {
        // Mint tokens to user1
        vm.prank(minter);
        sygToken.mint(user1, 1000 ether);

        // Verify initial balances
        assertEq(sygToken.balanceOf(user1), 1000 ether);
        assertEq(sygToken.balanceOf(user2), 0);

        // Force transfer from user1 to user2
        vm.prank(operator);
        vm.expectEmit(true, true, false, true);
        emit SygToken.ForcedTransfer(user1, user2, 500 ether);
        sygToken.forcedTransfer(user1, user2, 500 ether);

        // Verify balances after forced transfer
        assertEq(sygToken.balanceOf(user1), 500 ether);
        assertEq(sygToken.balanceOf(user2), 500 ether);
    }

    function test_ForcedTransfer_RequiresTokenUserRecipient() public {
        // Create a non-token-user address
        address nonTokenUser = address(0x333);

        // Mint tokens to user1
        vm.prank(minter);
        sygToken.mint(user1, 1000 ether);

        // Try to force transfer to non-token-user (this should fail)
        vm.prank(operator);
        vm.expectRevert(); // Should revert due to onlyTokenUser(_to)
        sygToken.forcedTransfer(user1, nonTokenUser, 500 ether);
    }

    function test_ForcedTransfer_RevertsWhenCallerNotAuthorized() public {
        // Mint tokens to user1
        vm.prank(minter);
        sygToken.mint(user1, 1000 ether);

        // Try forced transfer with unauthorized caller
        vm.prank(TEST_USER);
        vm.expectRevert(); // Will revert due to requiresAuth
        sygToken.forcedTransfer(user1, user2, 500 ether);
    }

    function test_ForcedTransfer_RevertsWhenPaused() public {
        // Setup pauser role
        vm.prank(address(sygToken));
        mockFactory.setPauser(operator, 1, true);

        // Mint tokens
        vm.prank(minter);
        sygToken.mint(user1, 1000 ether);

        // Pause contract
        vm.prank(operator);
        sygToken.pause();

        // Try forced transfer
        vm.prank(operator);
        vm.expectRevert(); // Will revert due to whenNotPaused
        sygToken.forcedTransfer(user1, user2, 500 ether);
    }

    function test_ForcedTransfer_RevertsWithInsufficientBalance() public {
        // Mint small amount to user1
        vm.prank(minter);
        sygToken.mint(user1, 100 ether);

        // Try to force transfer more than balance
        vm.prank(operator);
        vm.expectRevert(); // Will revert due to insufficient balance
        sygToken.forcedTransfer(user1, user2, 500 ether);
    }

    /* ======== UPDATE TOKEN URI TESTS ======== */

    function test_UpdateTokenURI_SucceedsWithAuthorizedCaller() public {
        string memory oldURI = sygToken.getTokenURI();
        string memory newURI = "https://newexample.com/token";

        vm.prank(operator);
        vm.expectEmit(false, false, false, true);
        emit SygToken.TokenURIUpdated(oldURI, newURI);
        sygToken.updateTokenURI(newURI);

        assertEq(sygToken.getTokenURI(), newURI);
    }

    function test_UpdateTokenURI_RevertsWhenCallerNotAuthorized() public {
        vm.prank(TEST_USER);
        vm.expectRevert(); // Will revert due to requiresAuth
        sygToken.updateTokenURI("https://newexample.com/token");
    }

    function test_UpdateTokenURI_RevertsWhenPaused() public {
        // Setup pauser role
        vm.prank(address(sygToken));
        mockFactory.setPauser(operator, 1, true);

        // Pause contract
        vm.prank(operator);
        sygToken.pause();

        // Try to update URI
        vm.prank(operator);
        vm.expectRevert(); // Will revert due to whenNotPaused
        sygToken.updateTokenURI("https://newexample.com/token");
    }

    function test_UpdateTokenURI_CanBeCalledMultipleTimes() public {
        string memory uri1 = "https://uri1.com";
        string memory uri2 = "https://uri2.com";
        string memory uri3 = "https://uri3.com";

        vm.startPrank(operator);

        sygToken.updateTokenURI(uri1);
        assertEq(sygToken.getTokenURI(), uri1);

        sygToken.updateTokenURI(uri2);
        assertEq(sygToken.getTokenURI(), uri2);

        sygToken.updateTokenURI(uri3);
        assertEq(sygToken.getTokenURI(), uri3);

        vm.stopPrank();
    }

    function test_UpdateTokenURI_RevertsWhenSettingSameURI() public {
        string memory currentURI = sygToken.getTokenURI();

        // Try to set the same URI
        vm.prank(operator);
        vm.expectRevert(abi.encodeWithSelector(SygToken.SameTokenURI.selector, currentURI));
        sygToken.updateTokenURI(currentURI);
    }

    function test_UpdateTokenURI_RevertsWhenSettingSameURIAfterUpdate() public {
        string memory newURI = "https://newuri.com";

        // Update to a new URI
        vm.prank(operator);
        sygToken.updateTokenURI(newURI);

        // Try to set the same URI again
        vm.prank(operator);
        vm.expectRevert(abi.encodeWithSelector(SygToken.SameTokenURI.selector, newURI));
        sygToken.updateTokenURI(newURI);
    }

    /* ======== RECOVER FUNDS - NATIVE TOKEN (ETH) TESTS ======== */

    function test_RecoverFunds_SucceedsWithNativeToken() public {
        // Set ETH balance directly using vm.deal
        vm.deal(address(sygToken), 10 ether);

        uint256 initialBalance = address(this).balance;

        // Recover ETH
        vm.prank(operator);
        vm.expectEmit(true, true, false, true);
        emit FundRecoveryCore.FundsRecovered(address(0), payable(address(this)), 5 ether, 5 ether);
        sygToken.recoverFunds(address(0), payable(address(this)), 5 ether);

        // Verify balances
        assertEq(address(sygToken).balance, 5 ether);
        assertEq(address(this).balance, initialBalance + 5 ether);
    }

    function test_RecoverFunds_SucceedsWithAllNativeTokens() public {
        // Set ETH balance directly using vm.deal
        vm.deal(address(sygToken), 10 ether);
        
        uint256 initialBalance = address(this).balance;

        // Recover all ETH
        vm.prank(operator);
        sygToken.recoverFunds(address(0), payable(address(this)), 10 ether);

        // Verify balances
        assertEq(address(sygToken).balance, 0);
        assertEq(address(this).balance, initialBalance + 10 ether);
    }

    function test_RecoverFunds_RevertsWhenNativeTokenTransferFails() public {
        // Set ETH balance directly using vm.deal
        vm.deal(address(sygToken), 10 ether);

        // Create a contract that rejects ETH
        RejectingReceiver rejecter = new RejectingReceiver();

        // Try to recover to rejecting contract
        vm.prank(operator);
        vm.expectRevert(FundRecoveryCore.TransferFailed.selector);
        sygToken.recoverFunds(address(0), payable(address(rejecter)), 5 ether);
    }

    /* ======== RECOVER FUNDS - ERC20 TOKEN TESTS ======== */

    function test_RecoverFunds_SucceedsWithERC20Token() public {
        // Mint tokens to the contract
        mockToken.mint(address(sygToken), 1000 ether);

        uint256 initialBalance = mockToken.balanceOf(address(this));

        // Recover tokens
        vm.prank(operator);
        vm.expectEmit(true, true, false, true);
        emit FundRecoveryCore.FundsRecovered(address(mockToken), address(this), 500 ether, 500 ether);
        sygToken.recoverFunds(address(mockToken), payable(address(this)), 500 ether);

        // Verify balances
        assertEq(mockToken.balanceOf(address(sygToken)), 500 ether);
        assertEq(mockToken.balanceOf(address(this)), initialBalance + 500 ether);
    }

    function test_RecoverFunds_SucceedsWithAllERC20Tokens() public {
        // Mint tokens to the contract
        mockToken.mint(address(sygToken), 1000 ether);
        
        uint256 initialBalance = mockToken.balanceOf(address(this));

        // Recover all tokens
        vm.prank(operator);
        sygToken.recoverFunds(address(mockToken), payable(address(this)), 1000 ether);

        // Verify balances
        assertEq(mockToken.balanceOf(address(sygToken)), 0);
        assertEq(mockToken.balanceOf(address(this)), initialBalance + 1000 ether);
    }

    function test_RecoverFunds_RevertsWhenERC20TransferFails() public {
        // Try to recover from failing token (no balance)
        vm.prank(operator);
        vm.expectRevert(FundRecoveryCore.TransferFailed.selector);
        sygToken.recoverFunds(address(failingToken), payable(address(this)), 100 ether);
    }

    function test_RecoverFunds_RevertsWhenERC20Reverts() public {
        uint256 amount = 1000e18;
        revertingToken.mint(address(sygToken), amount);

        vm.prank(operator);
        vm.expectRevert(FundRecoveryCore.TransferFailed.selector);
        sygToken.recoverFunds(address(revertingToken), payable(address(this)), amount);
    }

    function test_RecoverFunds_RevertsWhenERC20RevertsWithInsufficientBalance() public {
        uint256 amount = 1000e18;
        mockToken.mint(address(sygToken), amount / 2);

        // Try to transfer more than balance - should trigger underflow revert
        vm.prank(operator);
        vm.expectRevert();
        sygToken.recoverFunds(address(mockToken), payable(address(this)), amount);
    }

    function test_RecoverFunds_SucceedsWithNonStandardERC20NoReturn() public {
        uint256 amount = 1000e18;
        noReturnToken.mint(address(sygToken), amount);

        uint256 recipientBalanceBefore = noReturnToken.balanceOf(address(this));

        vm.prank(operator);
        sygToken.recoverFunds(address(noReturnToken), payable(address(this)), amount);

        // Verify
        assertEq(noReturnToken.balanceOf(address(this)), recipientBalanceBefore + amount);
        assertEq(noReturnToken.balanceOf(address(sygToken)), 0);
    }

    function test_RecoverFunds_EmitsCorrectAmountsForFeeOnTransferToken() public {
        // Mint fee-on-transfer tokens to the contract
        uint256 amount = 1000 ether;
        feeToken.mint(address(sygToken), amount);

        uint256 recipientBalanceBefore = feeToken.balanceOf(address(this));

        // Calculate expected amount after 10% fee
        uint256 expectedAmountReceived = amount - (amount * feeToken.FEE_PERCENTAGE() / 100); // 900 ether

        // Recover tokens
        vm.prank(operator);
        // The event should emit both requested amount (1000) and actual amount received (900)
        vm.expectEmit(true, true, false, true);
        emit FundRecoveryCore.FundsRecovered(address(feeToken), address(this), amount, expectedAmountReceived);
        sygToken.recoverFunds(address(feeToken), payable(address(this)), amount);

        // Verify the recipient actually received the amount after fees
        assertEq(feeToken.balanceOf(address(this)), recipientBalanceBefore + expectedAmountReceived);
        assertEq(feeToken.balanceOf(address(sygToken)), 0);
    }

    /* ======== RECOVER FUNDS - AUTHORIZATION TESTS ======== */

    function test_RecoverFunds_RevertsWhenCallerNotAuthorized() public {
        // Set ETH balance directly using vm.deal
        vm.deal(address(sygToken), 10 ether);

        // Try to recover with unauthorized caller
        vm.prank(TEST_USER);
        vm.expectRevert(); // Will revert due to requiresAuth
        sygToken.recoverFunds(address(0), payable(address(this)), 5 ether);
    }

    function test_RecoverFunds_RevertsWhenPaused() public {
        // Setup pauser role
        vm.prank(address(sygToken));
        mockFactory.setPauser(operator, 1, true);

        // Set ETH balance directly using vm.deal
        vm.deal(address(sygToken), 10 ether);

        // Pause contract
        vm.prank(operator);
        sygToken.pause();

        // Try to recover funds
        vm.prank(operator);
        vm.expectRevert(); // Will revert due to whenNotPaused
        sygToken.recoverFunds(address(0), payable(address(this)), 5 ether);
    }

    /* ======== INTEGRATION TESTS ======== */

    function test_Integration_RecoverMultipleTokenTypes() public {
        // Setup: Set ETH balance and mint ERC20 to contract
        vm.deal(address(sygToken), 10 ether);
        mockToken.mint(address(sygToken), 1000 ether);

        uint256 initialEthBalance = address(this).balance;
        uint256 initialTokenBalance = mockToken.balanceOf(address(this));

        // Recover partial ETH
        vm.startPrank(operator);
        sygToken.recoverFunds(address(0), payable(address(this)), 3 ether);
        
        // Recover partial ERC20
        sygToken.recoverFunds(address(mockToken), payable(address(this)), 300 ether);
        
        // Recover remaining ETH
        sygToken.recoverFunds(address(0), payable(address(this)), 7 ether);
        
        // Recover remaining ERC20
        sygToken.recoverFunds(address(mockToken), payable(address(this)), 700 ether);
        vm.stopPrank();

        // Verify all funds recovered
        assertEq(address(sygToken).balance, 0);
        assertEq(mockToken.balanceOf(address(sygToken)), 0);
        assertEq(address(this).balance, initialEthBalance + 10 ether);
        assertEq(mockToken.balanceOf(address(this)), initialTokenBalance + 1000 ether);
    }
}

/**
 * @title RejectingReceiver
 * @notice Contract that rejects ETH transfers for testing
 */
contract RejectingReceiver {
    // No receive or fallback function - will reject ETH
}
