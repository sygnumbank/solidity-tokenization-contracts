// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {SygTokenDestroyed} from "../contracts/SygTokenDestroyed.sol";
import {ISygDestroyedImplementation} from "../contracts/interfaces/ISygDestroyedImplementation.sol";
import {SygToken} from "apps/tokenization/SygToken/contracts/SygToken.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";
import {IERC20} from "libs/ERC20/interfaces/IERC20.sol";
import {PermissionedCore} from "libs/Permissioned/PermissionedCore.sol";
import {FundRecoveryCore} from "libs/FundRecovery/FundRecoveryCore.sol";

/**
 * @title MockERC20
 * @notice Mock ERC20 token for testing fund recovery
 */
contract MockERC20 is IERC20 {
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    uint256 private _totalSupply;
    string private _name;
    string private _symbol;
    uint8 private _decimals;
    mapping(address => uint256) private _nonces;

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

    function balanceOf(address _account) external view override returns (uint256) {
        return _balances[_account];
    }

    function allowance(address _owner, address _spender) external view override returns (uint256) {
        return _allowances[_owner][_spender];
    }

    function nonces(address _owner) external view override returns (uint256) {
        return _nonces[_owner];
    }

    function transfer(address _to, uint256 _value) external virtual override returns (bool) {
        _balances[msg.sender] -= _value;
        _balances[_to] += _value;
        emit Transfer(msg.sender, _to, _value);
        return true;
    }

    function approve(address _spender, uint256 _value) external override returns (bool) {
        _allowances[msg.sender][_spender] = _value;
        emit Approval(msg.sender, _spender, _value);
        return true;
    }

    function transferFrom(address _from, address _to, uint256 _value) external override returns (bool) {
        _allowances[_from][msg.sender] -= _value;
        _balances[_from] -= _value;
        _balances[_to] += _value;
        emit Transfer(_from, _to, _value);
        return true;
    }

    function permit(
        address _owner,
        address _spender,
        uint256 _value,
        uint256 _deadline,
        uint8 _v,
        bytes32 _r,
        bytes32 _s
    ) external override {
        // Not implemented for testing
    }

    function mint(address _to, uint256 _amount) external {
        _balances[_to] += _amount;
        _totalSupply += _amount;
        emit Transfer(address(0), _to, _amount);
    }
}

/**
 * @title MockERC20Failing
 * @notice Mock ERC20 token that always fails transfers for testing
 */
contract MockERC20Failing is MockERC20 {
    constructor() MockERC20("Failing", "FAIL", 18) {}

    function transfer(address, uint256) external pure override returns (bool) {
        return false;
    }
}

/**
 * @title MockERC20Reverting
 * @notice Mock ERC20 token that reverts on transfer (e.g., paused token, blacklist)
 */
contract MockERC20Reverting is MockERC20 {
    constructor() MockERC20("Reverting", "REVERT", 18) {}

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

/**
 * @title MockPermissionManager
 * @notice Mock permission manager that grants permissions to specific addresses
 */
contract MockPermissionManager {
    mapping(address => bool) public authorizedAddresses;
    mapping(address => TokenInfoData) public tokenInfos;
    address private _destroyedImplementation;

    struct TokenInfoData {
        address tokenAddress;
        uint16[] groupIds;
        address implementationAddress;
        uint16 customGroupId;
    }

    function setAuthorized(address _addr, bool _authorized) external {
        authorizedAddresses[_addr] = _authorized;
    }

    function canCall(address _address, bytes4) external view returns (bool) {
        return authorizedAddresses[_address];
    }

    function setTokenInfo(address _tokenAddress, uint16[] memory _groupIds, uint16 _customGroupId) external {
        tokenInfos[_tokenAddress] = TokenInfoData({
            tokenAddress: _tokenAddress,
            groupIds: _groupIds,
            implementationAddress: address(0),
            customGroupId: _customGroupId
        });
    }

    function getTokenInfo(address _tokenAddress) external view returns (
        address tokenAddress,
        uint16[] memory groupIds,
        address implementationAddress,
        uint16 customGroupId
    ) {
        TokenInfoData storage _data = tokenInfos[_tokenAddress];
        return (_data.tokenAddress, _data.groupIds, _data.implementationAddress, _data.customGroupId);
    }

    function getSygTokenDestroyedImplementation() external view returns (address) {
        return _destroyedImplementation;
    }

    function setDestroyedImplementation(address _newDestroyedImplementation) external {
        _destroyedImplementation = _newDestroyedImplementation;
    }

    function destroyToken(address _token) external {
        // Call upgradeToAndCall on the token with the destroyed implementation
        (bool _success,) = _token.call(
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", _destroyedImplementation, "")
        );
        require(_success, "Destroy token failed");
    }

    function executeTokenUpgrade(address _token) external {
        // Call executeUpgrade on the token
        (bool _success,) = _token.call(abi.encodeWithSignature("executeUpgrade()"));
        require(_success, "Execute upgrade failed");
    }
}

/**
 * @title TestSygTokenDestroyed
 * @notice Test wrapper for SygTokenDestroyed
 * @dev No internal functions to expose since upgrade functionality is removed by design.
 *      The contract uses UUPSNotUpgradeable library and has no upgrade methods.
 */
contract TestSygTokenDestroyed is SygTokenDestroyed {
    constructor(address _permissionManager) {
        _permissioned_init(_permissionManager);
    }
}

/**
 * @title SygTokenDestroyedTest
 * @notice Comprehensive test suite for SygTokenDestroyed contract
 */
contract SygTokenDestroyedTest is Test {
    /* ======== CONSTANTS ======== */

    /// @dev ERC-1967 implementation slot (keccak256('eip1967.proxy.implementation') - 1)
    bytes32 private constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    /* ======== STATE VARIABLES ======== */

    SygTokenDestroyed public destroyedToken;
    TestSygTokenDestroyed public testDestroyedToken;
    MockPermissionManager public permissionManager;
    MockERC20 public mockToken;
    MockERC20Failing public failingToken;
    MockERC20Reverting public revertingToken;
    MockERC20NoReturn public noReturnToken;
    MockERC20FeeOnTransfer public feeToken;

    address public admin = address(0x1234);
    address public recipient = payable(address(0x5678));
    address public unauthorized = address(0x9ABC);

    function setUp() public {
        // Deploy mock permission manager
        permissionManager = new MockPermissionManager();

        // Authorize admin and test contract
        permissionManager.setAuthorized(admin, true);
        permissionManager.setAuthorized(address(this), true);

        // Deploy test wrapper for internal function testing
        testDestroyedToken = new TestSygTokenDestroyed(address(permissionManager));

        // For main testing, use TestSygTokenDestroyed which initializes properly
        destroyedToken = testDestroyedToken;

        // Deploy mock ERC20 tokens
        mockToken = new MockERC20("Mock Token", "MOCK", 18);
        failingToken = new MockERC20Failing();
        revertingToken = new MockERC20Reverting();
        noReturnToken = new MockERC20NoReturn();
        feeToken = new MockERC20FeeOnTransfer();
    }

    /* ======== RECOVER FUNDS TESTS - NATIVE TOKEN ======== */

    function test_RecoverFunds_SucceedsWithNativeToken() public {
        // Setup: Send ETH to destroyed contract
        uint256 amount = 10 ether;
        vm.deal(address(destroyedToken), amount);

        uint256 recipientBalanceBefore = recipient.balance;

        // Execute recovery as admin
        vm.prank(admin);
        vm.expectEmit(true, true, true, true);
        emit FundRecoveryCore.FundsRecovered(address(0), recipient, amount, amount);
        destroyedToken.recoverFunds(address(0), payable(recipient), amount);

        // Verify
        assertEq(recipient.balance, recipientBalanceBefore + amount);
        assertEq(address(destroyedToken).balance, 0);
    }

    function test_RecoverFunds_SucceedsWithPartialNativeToken() public {
        // Setup: Send ETH to destroyed contract
        uint256 totalAmount = 10 ether;
        uint256 recoverAmount = 3 ether;
        vm.deal(address(destroyedToken), totalAmount);

        // Execute recovery as admin
        vm.prank(admin);
        destroyedToken.recoverFunds(address(0), payable(recipient), recoverAmount);

        // Verify
        assertEq(recipient.balance, recoverAmount);
        assertEq(address(destroyedToken).balance, totalAmount - recoverAmount);
    }

    /* ======== RECOVER FUNDS TESTS - ERC20 TOKEN ======== */

    function test_RecoverFunds_SucceedsWithERC20Token() public {
        // Setup: Send tokens to destroyed contract
        uint256 amount = 1000e18;
        mockToken.mint(address(destroyedToken), amount);

        uint256 recipientBalanceBefore = mockToken.balanceOf(recipient);

        // Execute recovery as admin
        vm.prank(admin);
        vm.expectEmit(true, true, true, true);
        emit FundRecoveryCore.FundsRecovered(address(mockToken), recipient, amount, amount);
        destroyedToken.recoverFunds(address(mockToken), payable(recipient), amount);

        // Verify
        assertEq(mockToken.balanceOf(recipient), recipientBalanceBefore + amount);
        assertEq(mockToken.balanceOf(address(destroyedToken)), 0);
    }

    function test_RecoverFunds_SucceedsWithPartialERC20Token() public {
        // Setup: Send tokens to destroyed contract
        uint256 totalAmount = 1000e18;
        uint256 recoverAmount = 300e18;
        mockToken.mint(address(destroyedToken), totalAmount);

        // Execute recovery as admin
        vm.prank(admin);
        destroyedToken.recoverFunds(address(mockToken), payable(recipient), recoverAmount);

        // Verify
        assertEq(mockToken.balanceOf(recipient), recoverAmount);
        assertEq(mockToken.balanceOf(address(destroyedToken)), totalAmount - recoverAmount);
    }

    function test_RecoverFunds_EmitsCorrectAmountForFeeOnTransferToken() public {
        // Setup: Send fee-on-transfer tokens to destroyed contract
        uint256 amount = 1000e18;
        feeToken.mint(address(destroyedToken), amount);

        uint256 recipientBalanceBefore = feeToken.balanceOf(recipient);

        // Calculate expected amount after 10% fee
        uint256 expectedAmountReceived = amount - (amount * feeToken.FEE_PERCENTAGE() / 100); // 900e18

        // Execute recovery as admin
        vm.prank(admin);
        // The event should emit both requested amount (1000e18) and actual amount received (900e18)
        vm.expectEmit(true, true, true, true);
        emit FundRecoveryCore.FundsRecovered(address(feeToken), recipient, amount, expectedAmountReceived);
        destroyedToken.recoverFunds(address(feeToken), payable(recipient), amount);

        // Verify the recipient actually received the amount after fees
        assertEq(feeToken.balanceOf(recipient), recipientBalanceBefore + expectedAmountReceived);
        assertEq(feeToken.balanceOf(address(destroyedToken)), 0);
    }

    /* ======== RECOVER FUNDS TESTS - ERROR CASES ======== */

    function test_RecoverFunds_RevertsWhenUnauthorized() public {
        uint256 amount = 1 ether;
        vm.deal(address(destroyedToken), amount);

        vm.prank(unauthorized);
        vm.expectRevert();
        destroyedToken.recoverFunds(address(0), payable(recipient), amount);
    }

    function test_RecoverFunds_RevertsWhenNativeTransferFails() public {
        uint256 amount = 1 ether;
        vm.deal(address(destroyedToken), amount);

        // Use a contract address that rejects ETH as recipient
        address rejectingContract = address(failingToken);

        vm.prank(admin);
        vm.expectRevert(FundRecoveryCore.TransferFailed.selector);
        destroyedToken.recoverFunds(address(0), payable(rejectingContract), amount);
    }

    function test_RecoverFunds_RevertsWhenERC20TransferFails() public {
        uint256 amount = 1000e18;
        failingToken.mint(address(destroyedToken), amount);

        vm.prank(admin);
        vm.expectRevert(FundRecoveryCore.TransferFailed.selector);
        destroyedToken.recoverFunds(address(failingToken), payable(recipient), amount);
    }

    function test_RecoverFunds_RevertsWhenERC20Reverts() public {
        uint256 amount = 1000e18;
        revertingToken.mint(address(destroyedToken), amount);

        vm.prank(admin);
        vm.expectRevert(FundRecoveryCore.TransferFailed.selector);
        destroyedToken.recoverFunds(address(revertingToken), payable(recipient), amount);
    }

    function test_RecoverFunds_RevertsWhenERC20RevertsWithInsufficientBalance() public {
        uint256 amount = 1000e18;
        mockToken.mint(address(destroyedToken), amount / 2);

        // Try to transfer more than balance - should trigger underflow revert
        vm.prank(admin);
        vm.expectRevert();
        destroyedToken.recoverFunds(address(mockToken), payable(recipient), amount);
    }

    function test_RecoverFunds_SucceedsWithNonStandardERC20NoReturn() public {
        uint256 amount = 1000e18;
        noReturnToken.mint(address(destroyedToken), amount);

        uint256 recipientBalanceBefore = noReturnToken.balanceOf(recipient);

        vm.prank(admin);
        destroyedToken.recoverFunds(address(noReturnToken), payable(recipient), amount);

        // Verify
        assertEq(noReturnToken.balanceOf(recipient), recipientBalanceBefore + amount);
        assertEq(noReturnToken.balanceOf(address(destroyedToken)), 0);
    }

    /* ======== UPGRADE AUTHORIZATION TESTS ======== */

    function test_NoUpgradeFunctionality() public view {
        // Verify that the contract does not have upgradeToAndCall function
        // The contract uses UUPSNotUpgradeable library and has no upgrade methods by design
        // This test simply confirms that the contract is deployed successfully without upgrade capability
        
        // Contract should still expose proxiableUUID for UUPS compatibility
        bytes32 uuid = destroyedToken.proxiableUUID();
        // Should return the IMPLEMENTATION_SLOT constant
        assertEq(uuid, IMPLEMENTATION_SLOT);
    }

    /* ======== FALLBACK TESTS ======== */

    function test_Fallback_RevertsOnUnknownCall() public {
        vm.prank(admin);
        (bool success, bytes memory data) = address(destroyedToken).call(abi.encodeWithSignature("nonExistentFunction()"));
        assertFalse(success);
        assertEq(bytes4(data), ISygDestroyedImplementation.ContractDestroyed.selector);
    }

    /* ======== MARKER FUNCTION TESTS ======== */

    function test_IsSygTokenDestroyedImplementation_ReturnsTrue() public view {
        // Test that the marker function returns true
        assertTrue(destroyedToken.isSygTokenDestroyedImplementation());
    }

    /* ======== INTEGRATION TESTS ======== */

    function test_PermissionManagerState_PreservedAfterUpgrade() public {
        // Deploy SygToken with proxy
        SygToken sygTokenImpl = new SygToken();
        uint256 timelockDelay = 1 days;
        bytes memory initData = abi.encodeWithSelector(
            SygToken.initialize.selector,
            "Test Token",
            "TEST",
            18,
            "ipfs://test",
            address(permissionManager),
            timelockDelay
        );
        UUPSProxy proxy = new UUPSProxy(address(sygTokenImpl), initData);
        SygToken sygToken = SygToken(address(proxy));

        // Setup token info and permissions
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        permissionManager.setTokenInfo(address(sygToken), groupIds, 0);
        permissionManager.setAuthorized(address(permissionManager), true);

        // Fund the token contract
        mockToken.mint(address(sygToken), 1000e18);
        vm.deal(address(sygToken), 10 ether);

        // Deploy destroyed implementation
        SygTokenDestroyed destroyedImpl = new SygTokenDestroyed();
        
        // Set destroyed implementation in permission manager
        permissionManager.setDestroyedImplementation(address(destroyedImpl));

        // Destroy the token (this schedules the upgrade due to timelock)
        vm.prank(admin);
        permissionManager.destroyToken(address(sygToken));

        // Fast forward and execute upgrade
        vm.warp(block.timestamp + timelockDelay + 1);
        vm.prank(admin);
        permissionManager.executeTokenUpgrade(address(sygToken));

        // Cast to destroyed contract
        SygTokenDestroyed destroyed = SygTokenDestroyed(payable(address(proxy)));

        // Test 1: Authorized user (admin) can recover funds
        vm.prank(admin);
        destroyed.recoverFunds(address(mockToken), payable(recipient), 100e18);
        assertEq(mockToken.balanceOf(recipient), 100e18, "Admin should be able to recover ERC20");

        vm.prank(admin);
        destroyed.recoverFunds(address(0), payable(recipient), 1 ether);
        assertEq(recipient.balance, 1 ether, "Admin should be able to recover native token");

        // Test 2: Unauthorized user cannot recover funds
        vm.prank(unauthorized);
        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        destroyed.recoverFunds(address(mockToken), payable(unauthorized), 100e18);

        vm.prank(unauthorized);
        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        destroyed.recoverFunds(address(0), payable(unauthorized), 1 ether);

        // Test 3: Verify remaining balances unchanged
        assertEq(mockToken.balanceOf(address(destroyed)), 900e18, "Remaining ERC20 balance correct");
        assertEq(address(destroyed).balance, 9 ether, "Remaining native balance correct");
    }

    function test_FullDestroyFlow_FromSygTokenToDestroyed() public {
        // Deploy SygToken
        SygToken sygTokenImpl = new SygToken();
        uint256 timelockDelay = 1 days;
        bytes memory initData = abi.encodeWithSelector(
            SygToken.initialize.selector,
            "Test Token",
            "TEST",
            18,
            "ipfs://test",
            address(permissionManager),
            timelockDelay
        );
        UUPSProxy proxy = new UUPSProxy(address(sygTokenImpl), initData);
        SygToken sygToken = SygToken(address(proxy));

        // Setup token info in permission manager
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        permissionManager.setTokenInfo(address(sygToken), groupIds, 0);

        // Authorize permission manager to call destroy
        permissionManager.setAuthorized(address(permissionManager), true);

        // Fund the token contract
        mockToken.mint(address(sygToken), 1000e18);
        vm.deal(address(sygToken), 10 ether);

        // Deploy destroyed implementation
        SygTokenDestroyed destroyedImpl = new SygTokenDestroyed();
        
        // Set destroyed implementation in permission manager
        permissionManager.setDestroyedImplementation(address(destroyedImpl));

        // Destroy the token (queue upgrade)
        vm.prank(admin);
        permissionManager.destroyToken(address(sygToken));

        // Fast forward time past timelock delay
        vm.warp(block.timestamp + timelockDelay + 1);

        // Execute the upgrade
        vm.prank(admin);
        permissionManager.executeTokenUpgrade(address(sygToken));

        // Now the proxy points to destroyed implementation
        SygTokenDestroyed destroyed = SygTokenDestroyed(payable(address(proxy)));

        // Verify we can recover funds
        vm.prank(admin);
        destroyed.recoverFunds(address(mockToken), payable(recipient), 500e18);
        assertEq(mockToken.balanceOf(recipient), 500e18);

        vm.prank(admin);
        destroyed.recoverFunds(address(0), payable(recipient), 5 ether);
        assertEq(recipient.balance, 5 ether);

        // Verify upgrade is permanently blocked by design
        // SygTokenDestroyed uses UUPSNotUpgradeable library and has no upgradeToAndCall function
        // The contract exposes proxiableUUID for UUPS compatibility but provides no upgrade methods
        // Note: proxiableUUID must be called on the implementation, not through the proxy
        bytes32 uuid = destroyedImpl.proxiableUUID();
        assertEq(uuid, IMPLEMENTATION_SLOT);
    }
}

/**
 * @title MockContractWithoutMarker
 * @notice Mock contract for testing checker library negative cases
 */
contract MockContractWithoutMarker {
    function someFunction() external pure returns (bool) {
        return true;
    }
}

/**
 * @title MockContractWithWrongReturnData
 * @notice Mock contract that returns wrong data for marker function
 */
contract MockContractWithWrongReturnData {
    function isSygTokenDestroyedImplementation() external pure returns (string memory) {
        return "wrong"; // Wrong return type - returns string instead of bool
    }
}

/**
 * @title MockContractWithFalseMarker
 * @notice Mock contract that has marker function but returns false
 */
contract MockContractWithFalseMarker {
    function isSygTokenDestroyedImplementation() external pure returns (bool) {
        return false;
    }
}

/**
 * @title CheckerWrapper
 * @notice Wrapper contract to test interface validation with vm.expectRevert
 */
contract CheckerWrapper {
    error InvalidSygTokenDestroyedImplementation();

    function check(address _implementationAddress) external view {
        // Check if address contains code
        if (_implementationAddress.code.length == 0) {
            revert InvalidSygTokenDestroyedImplementation();
        }

        // Call the marker function and verify it returns true
        bool _isImplementation = ISygDestroyedImplementation(_implementationAddress)
            .isSygTokenDestroyedImplementation();

        // Revert if the marker function returns false
        if (!_isImplementation) {
            revert InvalidSygTokenDestroyedImplementation();
        }
    }
}

/**
 * @title SygTokenDestroyedCheckerTest
 * @notice Test suite for ISygDestroyedImplementation interface validation
 */
contract SygTokenDestroyedCheckerTest is Test {
    SygTokenDestroyed public validDestroyedToken;
    MockContractWithoutMarker public contractWithoutMarker;
    MockContractWithWrongReturnData public contractWithWrongReturn;
    MockContractWithFalseMarker public contractWithFalseMarker;
    CheckerWrapper public wrapper;

    function setUp() public {
        // Deploy a valid destroyed token
        validDestroyedToken = new SygTokenDestroyed();

        // Deploy mock contracts
        contractWithoutMarker = new MockContractWithoutMarker();
        contractWithWrongReturn = new MockContractWithWrongReturnData();
        contractWithFalseMarker = new MockContractWithFalseMarker();

        // Deploy wrapper for testing reverts
        wrapper = new CheckerWrapper();
    }

    /* ======== POSITIVE TESTS ======== */

    function test_IsSygTokenDestroyed_SucceedsForValidImplementation() public view {
        // Should not revert for valid implementation
        wrapper.check(address(validDestroyedToken));
    }

    /* ======== NEGATIVE TESTS ======== */

    function test_IsSygTokenDestroyed_RevertsForAddressZero() public {
        vm.expectRevert(CheckerWrapper.InvalidSygTokenDestroyedImplementation.selector);
        wrapper.check(address(0));
    }

    function test_IsSygTokenDestroyed_RevertsForEOA() public {
        address eoa = address(0x1234567890123456789012345678901234567890);
        vm.expectRevert(CheckerWrapper.InvalidSygTokenDestroyedImplementation.selector);
        wrapper.check(eoa);
    }

    function test_IsSygTokenDestroyed_RevertsForContractWithoutMarker() public {
        vm.expectRevert();
        wrapper.check(address(contractWithoutMarker));
    }

    function test_IsSygTokenDestroyed_RevertsForContractWithWrongReturnData() public {
        vm.expectRevert();
        wrapper.check(address(contractWithWrongReturn));
    }

    function test_IsSygTokenDestroyed_RevertsForContractReturningFalse() public {
        vm.expectRevert(CheckerWrapper.InvalidSygTokenDestroyedImplementation.selector);
        wrapper.check(address(contractWithFalseMarker));
    }
}
