// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {FundRecoveryCore} from "../FundRecoveryCore.sol";
import {IERC20} from "libs/ERC20/interfaces/IERC20.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title TestFundRecovery
 * @notice Test contract that implements FundRecoveryCore for testing
 */
contract TestFundRecovery is FundRecoveryCore {
    /**
     * @notice Public wrapper to call internal _recoverFunds
     */
    function recoverFunds(address _token, address payable _to, uint256 _amount) external {
        _recoverFunds(_token, _to, _amount);
    }

    /**
     * @notice Allows contract to receive ETH
     */
    receive() external payable {}
}

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title MockERC20
 * @notice Standard ERC20 token for testing
 */
contract MockERC20 is IERC20 {
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    mapping(address => uint256) private _nonces;
    uint256 private _totalSupply;
    string private _name;
    string private _symbol;
    uint8 private _decimals;

    constructor(string memory name_, string memory symbol_, uint8 decimals_) {
        _name = name_;
        _symbol = symbol_;
        _decimals = decimals_;
    }

    function name() external view override returns (string memory) {
        return _name;
    }

    function symbol() external view override returns (string memory) {
        return _symbol;
    }

    function decimals() external view override returns (uint8) {
        return _decimals;
    }

    function totalSupply() external view override returns (uint256) {
        return _totalSupply;
    }

    function balanceOf(address account) external view override returns (uint256) {
        return _balances[account];
    }

    function transfer(address to, uint256 amount) external override returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }

    function allowance(address owner, address spender) external view override returns (uint256) {
        return _allowances[owner][spender];
    }

    function approve(address spender, uint256 amount) external override returns (bool) {
        _allowances[msg.sender][spender] = amount;
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external override returns (bool) {
        uint256 currentAllowance = _allowances[from][msg.sender];
        require(currentAllowance >= amount, "ERC20: insufficient allowance");
        _allowances[from][msg.sender] = currentAllowance - amount;
        _transfer(from, to, amount);
        return true;
    }

    function nonces(address owner) external view override returns (uint256) {
        return _nonces[owner];
    }

    function permit(address, address, uint256, uint256, uint8, bytes32, bytes32) external pure override {
        revert("Not implemented");
    }

    function DOMAIN_SEPARATOR() external pure returns (bytes32) {
        return bytes32(0);
    }

    function mint(address to, uint256 amount) external {
        _totalSupply += amount;
        _balances[to] += amount;
    }

    function _transfer(address from, address to, uint256 amount) internal {
        require(_balances[from] >= amount, "ERC20: insufficient balance");
        _balances[from] -= amount;
        _balances[to] += amount;
    }
}

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title MockERC20FeeOnTransfer
 * @notice ERC20 token that charges a fee on transfer
 */
contract MockERC20FeeOnTransfer is IERC20 {
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    mapping(address => uint256) private _nonces;
    uint256 private _totalSupply;
    uint256 public transferFeePercent = 10; // 10% fee

    function name() external pure override returns (string memory) {
        return "Fee Token";
    }

    function symbol() external pure override returns (string memory) {
        return "FEE";
    }

    function decimals() external pure override returns (uint8) {
        return 18;
    }

    function totalSupply() external view override returns (uint256) {
        return _totalSupply;
    }

    function balanceOf(address account) external view override returns (uint256) {
        return _balances[account];
    }

    function transfer(address to, uint256 amount) external override returns (bool) {
        uint256 fee = (amount * transferFeePercent) / 100;
        uint256 amountAfterFee = amount - fee;

        _balances[msg.sender] -= amount;
        _balances[to] += amountAfterFee;
        // Fee is burned
        _totalSupply -= fee;

        return true;
    }

    function allowance(address owner, address spender) external view override returns (uint256) {
        return _allowances[owner][spender];
    }

    function approve(address spender, uint256 amount) external override returns (bool) {
        _allowances[msg.sender][spender] = amount;
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external override returns (bool) {
        uint256 currentAllowance = _allowances[from][msg.sender];
        require(currentAllowance >= amount, "ERC20: insufficient allowance");
        _allowances[from][msg.sender] = currentAllowance - amount;

        uint256 fee = (amount * transferFeePercent) / 100;
        uint256 amountAfterFee = amount - fee;

        _balances[from] -= amount;
        _balances[to] += amountAfterFee;
        _totalSupply -= fee;

        return true;
    }

    function nonces(address owner) external view override returns (uint256) {
        return _nonces[owner];
    }

    function permit(address, address, uint256, uint256, uint8, bytes32, bytes32) external pure override {
        revert("Not implemented");
    }

    function DOMAIN_SEPARATOR() external pure returns (bytes32) {
        return bytes32(0);
    }

    function mint(address to, uint256 amount) external {
        _totalSupply += amount;
        _balances[to] += amount;
    }
}

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title MockERC20Reverting
 * @notice ERC20 token that reverts on transfer
 */
contract MockERC20Reverting is IERC20 {
    mapping(address => uint256) private _balances;
    mapping(address => uint256) private _nonces;

    function name() external pure override returns (string memory) {
        return "Reverting Token";
    }

    function symbol() external pure override returns (string memory) {
        return "REVERT";
    }

    function decimals() external pure override returns (uint8) {
        return 18;
    }

    function totalSupply() external pure override returns (uint256) {
        return 0;
    }

    function balanceOf(address account) external view override returns (uint256) {
        return _balances[account];
    }

    function transfer(address, uint256) external pure override returns (bool) {
        revert("Transfer failed");
    }

    function allowance(address, address) external pure override returns (uint256) {
        return 0;
    }

    function approve(address, uint256) external pure override returns (bool) {
        return true;
    }

    function transferFrom(address, address, uint256) external pure override returns (bool) {
        revert("Transfer failed");
    }

    function nonces(address owner) external view override returns (uint256) {
        return _nonces[owner];
    }

    function permit(address, address, uint256, uint256, uint8, bytes32, bytes32) external pure override {
        revert("Not implemented");
    }

    function DOMAIN_SEPARATOR() external pure returns (bytes32) {
        return bytes32(0);
    }

    function mint(address to, uint256 amount) external {
        _balances[to] += amount;
    }
}

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title MockERC20ReturnsFalse
 * @notice ERC20 token that returns false instead of reverting
 */
contract MockERC20ReturnsFalse is IERC20 {
    mapping(address => uint256) private _balances;
    mapping(address => uint256) private _nonces;

    function name() external pure override returns (string memory) {
        return "False Token";
    }

    function symbol() external pure override returns (string memory) {
        return "FALSE";
    }

    function decimals() external pure override returns (uint8) {
        return 18;
    }

    function totalSupply() external pure override returns (uint256) {
        return 0;
    }

    function balanceOf(address account) external view override returns (uint256) {
        return _balances[account];
    }

    function transfer(address, uint256) external pure override returns (bool) {
        return false;
    }

    function allowance(address, address) external pure override returns (uint256) {
        return 0;
    }

    function approve(address, uint256) external pure override returns (bool) {
        return true;
    }

    function transferFrom(address, address, uint256) external pure override returns (bool) {
        return false;
    }

    function nonces(address owner) external view override returns (uint256) {
        return _nonces[owner];
    }

    function permit(address, address, uint256, uint256, uint8, bytes32, bytes32) external pure override {
        revert("Not implemented");
    }

    function DOMAIN_SEPARATOR() external pure returns (bytes32) {
        return bytes32(0);
    }

    function mint(address to, uint256 amount) external {
        _balances[to] += amount;
    }
}

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title MockERC20NoReturn
 * @notice Non-standard ERC20 token that doesn't return a value (like USDT)
 */
contract MockERC20NoReturn {
    mapping(address => uint256) private _balances;
    mapping(address => uint256) private _nonces;

    function name() external pure returns (string memory) {
        return "No Return Token";
    }

    function symbol() external pure returns (string memory) {
        return "NORET";
    }

    function decimals() external pure returns (uint8) {
        return 6;
    }

    function totalSupply() external pure returns (uint256) {
        return 0;
    }

    function balanceOf(address account) external view returns (uint256) {
        return _balances[account];
    }

    // No return value - like USDT
    function transfer(address to, uint256 amount) external {
        require(_balances[msg.sender] >= amount, "Insufficient balance");
        _balances[msg.sender] -= amount;
        _balances[to] += amount;
    }

    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }

    function approve(address, uint256) external pure {
        // No return
    }

    function transferFrom(address, address, uint256) external pure {
        revert("Not implemented");
    }

    function mint(address to, uint256 amount) external {
        _balances[to] += amount;
    }
}

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title MockRejectEther
 * @notice Contract that rejects ETH transfers
 */
contract MockRejectEther {
    // No receive() or fallback() - will reject ETH
}

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title FundRecoveryCoreTest
 * @notice Comprehensive test suite for FundRecoveryCore
 */
contract FundRecoveryCoreTest is Test {
    TestFundRecovery public fundRecovery;
    MockERC20 public standardToken;
    MockERC20FeeOnTransfer public feeToken;
    MockERC20Reverting public revertingToken;
    MockERC20ReturnsFalse public falseToken;
    MockERC20NoReturn public noReturnToken;
    MockRejectEther public rejectEther;

    address public recipient = address(0x1234);

    /* ======== EVENTS ======== */

    event FundsRecovered(
        address indexed token,
        address indexed to,
        uint256 requestedAmount,
        uint256 actualAmountReceived
    );

    function setUp() public {
        fundRecovery = new TestFundRecovery();
        standardToken = new MockERC20("Standard Token", "STD", 18);
        feeToken = new MockERC20FeeOnTransfer();
        revertingToken = new MockERC20Reverting();
        falseToken = new MockERC20ReturnsFalse();
        noReturnToken = new MockERC20NoReturn();
        rejectEther = new MockRejectEther();
    }

    /* ======== NATIVE TOKEN (ETH) TESTS ======== */

    function test_RecoverFunds_SucceedsWithNativeToken() public {
        // Fund the contract with ETH
        vm.deal(address(fundRecovery), 10 ether);
        uint256 amount = 5 ether;

        uint256 recipientBalanceBefore = recipient.balance;

        // Expect event
        vm.expectEmit(true, true, false, true);
        emit FundsRecovered(address(0), recipient, amount, amount);

        // Recover ETH
        fundRecovery.recoverFunds(address(0), payable(recipient), amount);

        // Verify balances
        assertEq(address(fundRecovery).balance, 5 ether);
        assertEq(recipient.balance, recipientBalanceBefore + amount);
    }

    function test_RecoverFunds_SucceedsWithAllNativeTokens() public {
        // Fund the contract with ETH
        uint256 amount = 10 ether;
        vm.deal(address(fundRecovery), amount);

        uint256 recipientBalanceBefore = recipient.balance;

        // Expect event
        vm.expectEmit(true, true, false, true);
        emit FundsRecovered(address(0), recipient, amount, amount);

        // Recover all ETH
        fundRecovery.recoverFunds(address(0), payable(recipient), amount);

        // Verify balances
        assertEq(address(fundRecovery).balance, 0);
        assertEq(recipient.balance, recipientBalanceBefore + amount);
    }

    function test_RecoverFunds_RevertsWhenNativeTokenTransferFails() public {
        // Fund the contract with ETH
        vm.deal(address(fundRecovery), 10 ether);

        // Try to send ETH to a contract that rejects it
        vm.expectRevert(FundRecoveryCore.TransferFailed.selector);
        fundRecovery.recoverFunds(address(0), payable(address(rejectEther)), 5 ether);
    }

    function test_RecoverFunds_RevertsWhenInsufficientNativeTokenBalance() public {
        // Fund the contract with less ETH than requested
        vm.deal(address(fundRecovery), 1 ether);

        // Try to recover more than available
        vm.expectRevert();
        fundRecovery.recoverFunds(address(0), payable(recipient), 5 ether);
    }

    /* ======== STANDARD ERC20 TOKEN TESTS ======== */

    function test_RecoverFunds_SucceedsWithStandardERC20() public {
        // Fund the contract with tokens
        uint256 amount = 1000 ether;
        standardToken.mint(address(fundRecovery), amount);

        uint256 recipientBalanceBefore = standardToken.balanceOf(recipient);

        // Expect event
        vm.expectEmit(true, true, false, true);
        emit FundsRecovered(address(standardToken), recipient, amount, amount);

        // Recover tokens
        fundRecovery.recoverFunds(address(standardToken), payable(recipient), amount);

        // Verify balances
        assertEq(standardToken.balanceOf(address(fundRecovery)), 0);
        assertEq(standardToken.balanceOf(recipient), recipientBalanceBefore + amount);
    }

    function test_RecoverFunds_SucceedsWithPartialERC20Amount() public {
        // Fund the contract with tokens
        uint256 totalAmount = 1000 ether;
        uint256 recoverAmount = 500 ether;
        standardToken.mint(address(fundRecovery), totalAmount);

        uint256 recipientBalanceBefore = standardToken.balanceOf(recipient);

        // Expect event
        vm.expectEmit(true, true, false, true);
        emit FundsRecovered(address(standardToken), recipient, recoverAmount, recoverAmount);

        // Recover partial amount
        fundRecovery.recoverFunds(address(standardToken), payable(recipient), recoverAmount);

        // Verify balances
        assertEq(standardToken.balanceOf(address(fundRecovery)), totalAmount - recoverAmount);
        assertEq(standardToken.balanceOf(recipient), recipientBalanceBefore + recoverAmount);
    }

    function test_RecoverFunds_RevertsWhenERC20InsufficientBalance() public {
        // Fund the contract with less tokens than requested
        standardToken.mint(address(fundRecovery), 100 ether);

        // Try to recover more than available
        vm.expectRevert(FundRecoveryCore.TransferFailed.selector);
        fundRecovery.recoverFunds(address(standardToken), payable(recipient), 1000 ether);
    }

    /* ======== FEE-ON-TRANSFER TOKEN TESTS ======== */

    function test_RecoverFunds_SucceedsWithFeeOnTransferToken() public {
        // Fund the contract with fee tokens
        uint256 amount = 1000 ether;
        feeToken.mint(address(fundRecovery), amount);

        uint256 recipientBalanceBefore = feeToken.balanceOf(recipient);

        // Calculate expected amount after 10% fee
        uint256 expectedAmountReceived = amount - (amount * 10 / 100);

        // Expect event with different requested and actual amounts
        vm.expectEmit(true, true, false, true);
        emit FundsRecovered(address(feeToken), recipient, amount, expectedAmountReceived);

        // Recover tokens
        fundRecovery.recoverFunds(address(feeToken), payable(recipient), amount);

        // Verify recipient received the amount after fees
        assertEq(feeToken.balanceOf(recipient), recipientBalanceBefore + expectedAmountReceived);
    }

    function test_RecoverFunds_EmitsCorrectAmountsForFeeOnTransferToken() public {
        // Fund the contract
        uint256 requestedAmount = 1000 ether;
        feeToken.mint(address(fundRecovery), requestedAmount);

        // Calculate expected amount after fee
        uint256 expectedReceived = requestedAmount - (requestedAmount * 10 / 100);

        // Verify event emits both requested and actual amounts
        vm.expectEmit(true, true, false, true);
        emit FundsRecovered(address(feeToken), recipient, requestedAmount, expectedReceived);

        fundRecovery.recoverFunds(address(feeToken), payable(recipient), requestedAmount);
    }

    /* ======== NON-STANDARD TOKEN TESTS ======== */

    function test_RecoverFunds_SucceedsWithNoReturnToken() public {
        // Fund the contract with non-standard tokens (like USDT)
        uint256 amount = 1000e6; // 6 decimals
        noReturnToken.mint(address(fundRecovery), amount);

        uint256 recipientBalanceBefore = noReturnToken.balanceOf(recipient);

        // Expect event
        vm.expectEmit(true, true, false, true);
        emit FundsRecovered(address(noReturnToken), recipient, amount, amount);

        // Recover tokens - should work despite no return value
        fundRecovery.recoverFunds(address(noReturnToken), payable(recipient), amount);

        // Verify balances
        assertEq(noReturnToken.balanceOf(address(fundRecovery)), 0);
        assertEq(noReturnToken.balanceOf(recipient), recipientBalanceBefore + amount);
    }

    /* ======== FAILING TOKEN TESTS ======== */

    function test_RecoverFunds_RevertsWhenTokenRevertsOnTransfer() public {
        // Fund the contract with reverting tokens
        revertingToken.mint(address(fundRecovery), 1000 ether);

        // Should revert with TransferFailed
        vm.expectRevert(FundRecoveryCore.TransferFailed.selector);
        fundRecovery.recoverFunds(address(revertingToken), payable(recipient), 100 ether);
    }

    function test_RecoverFunds_RevertsWhenTokenReturnsFalse() public {
        // Fund the contract with false-returning tokens
        falseToken.mint(address(fundRecovery), 1000 ether);

        // Should revert with TransferFailed when token returns false
        vm.expectRevert(FundRecoveryCore.TransferFailed.selector);
        fundRecovery.recoverFunds(address(falseToken), payable(recipient), 100 ether);
    }

    /* ======== EDGE CASE TESTS ======== */

    function test_RecoverFunds_SucceedsWithZeroAmount() public {
        // This tests the edge case of recovering 0 tokens
        standardToken.mint(address(fundRecovery), 1000 ether);

        uint256 recipientBalanceBefore = standardToken.balanceOf(recipient);

        // Expect event with 0 amounts
        vm.expectEmit(true, true, false, true);
        emit FundsRecovered(address(standardToken), recipient, 0, 0);

        // Recover 0 tokens
        fundRecovery.recoverFunds(address(standardToken), payable(recipient), 0);

        // Verify no change in balances
        assertEq(standardToken.balanceOf(recipient), recipientBalanceBefore);
    }

    function test_RecoverFunds_SucceedsWithZeroNativeAmount() public {
        // Fund the contract
        vm.deal(address(fundRecovery), 10 ether);

        uint256 recipientBalanceBefore = recipient.balance;

        // Expect event with 0 amounts
        vm.expectEmit(true, true, false, true);
        emit FundsRecovered(address(0), recipient, 0, 0);

        // Recover 0 ETH
        fundRecovery.recoverFunds(address(0), payable(recipient), 0);

        // Verify no change in balance
        assertEq(recipient.balance, recipientBalanceBefore);
    }

    function test_RecoverFunds_SucceedsMultipleTimes() public {
        // Test multiple sequential recoveries
        vm.deal(address(fundRecovery), 10 ether);
        standardToken.mint(address(fundRecovery), 1000 ether);

        // First recovery - ETH
        fundRecovery.recoverFunds(address(0), payable(recipient), 3 ether);
        assertEq(recipient.balance, 3 ether);

        // Second recovery - Tokens
        fundRecovery.recoverFunds(address(standardToken), payable(recipient), 300 ether);
        assertEq(standardToken.balanceOf(recipient), 300 ether);

        // Third recovery - More ETH
        fundRecovery.recoverFunds(address(0), payable(recipient), 2 ether);
        assertEq(recipient.balance, 5 ether);

        // Fourth recovery - More tokens
        fundRecovery.recoverFunds(address(standardToken), payable(recipient), 200 ether);
        assertEq(standardToken.balanceOf(recipient), 500 ether);
    }

    function test_RecoverFunds_WorksWithDifferentRecipients() public {
        address recipient1 = address(0x1111);
        address recipient2 = address(0x2222);

        vm.deal(address(fundRecovery), 10 ether);
        standardToken.mint(address(fundRecovery), 1000 ether);

        // Recover to first recipient
        fundRecovery.recoverFunds(address(0), payable(recipient1), 3 ether);
        fundRecovery.recoverFunds(address(standardToken), payable(recipient1), 300 ether);

        // Recover to second recipient
        fundRecovery.recoverFunds(address(0), payable(recipient2), 4 ether);
        fundRecovery.recoverFunds(address(standardToken), payable(recipient2), 400 ether);

        // Verify balances
        assertEq(recipient1.balance, 3 ether);
        assertEq(recipient2.balance, 4 ether);
        assertEq(standardToken.balanceOf(recipient1), 300 ether);
        assertEq(standardToken.balanceOf(recipient2), 400 ether);
    }

    /* ======== RECEIVE FUNCTION TEST ======== */

    function test_ContractCanReceiveEther() public {
        // Verify the test contract can receive ETH
        uint256 amount = 5 ether;
        vm.deal(address(this), amount);

        (bool success,) = address(fundRecovery).call{value: amount}("");
        assertTrue(success);
        assertEq(address(fundRecovery).balance, amount);
    }
}
