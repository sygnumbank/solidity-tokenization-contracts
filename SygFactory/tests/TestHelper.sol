// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../contracts/SygFactory.sol";
import {Initializable} from "libs/Initializable/Initializable.sol";
import {UUPSUpgradeable} from "libs/UUPS/UUPSUpgradeable.sol";
import {UUPSTimelockUpgradeable} from "libs/UUPS/UUPSTimelockUpgradeable.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";

/// @title TestHelper
/// @notice Helper contract containing recurrent test setup and utility functions for SygFactory tests
contract TestHelper is Test {
    // Common addresses used across tests
    address public deployer;           // PLATFORM_ADMIN role
    address public roleManager;        // ROLE_MANAGER role (set automatically during initialization)
    address public roleManagerWallet;  // Reserved for future use
    address public operatorWallet;     // OPERATOR role (assigned by roleManager)
    address public testUser;           // Regular user
    address public unauthorizedUser;   // No roles

    // Contract instances
    SygFactory public sygFactory;
    MockSygTokenV1 public mockTokenImplementation;
    MockSygTokenDestroyed public mockDestroyedImplementation;

    /// @notice Sets up common test addresses and deploys SygFactory
    function _setUpAddressesAndDeploy() internal {
        deployer = makeAddr("deployer");                    // PLATFORM_ADMIN
        roleManager = makeAddr("roleManager");              // System role manager
        roleManagerWallet = makeAddr("roleManagerWallet");  // ROLE_MANAGER role
        operatorWallet = makeAddr("operatorWallet");        // OPERATOR role
        testUser = makeAddr("testUser");                    // Regular user
        unauthorizedUser = makeAddr("unauthorized");        // No roles

        // Deploy implementation
        vm.prank(deployer);
        SygFactory _implementation = new SygFactory();

        // Deploy proxy with implementation (no initialization data yet)
        vm.prank(deployer);
        UUPSProxy _proxy = new UUPSProxy(address(_implementation), "");

        // Cast proxy to SygFactory interface
        sygFactory = SygFactory(address(_proxy));

        // Deploy mock token implementation
        mockTokenImplementation = new MockSygTokenV1();
        mockDestroyedImplementation = new MockSygTokenDestroyed();
    }

    /// @notice Initializes SygFactory with proper role hierarchy
    function _initializeFactory() internal {
        // Deploy and initialize the factory
        // - deployer gets PLATFORM_ADMIN role
        // - roleManager gets ROLE_MANAGER role
        vm.prank(deployer);
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Give OPERATOR role to operatorWallet (done by roleManager who has ROLE_MANAGER)
        vm.prank(roleManager);
        sygFactory.updateOperator(0, operatorWallet, true);

        // Give roleManager OPERATOR role so they can test token user/blacklist token user functions
        vm.prank(roleManager);
        sygFactory.updateOperator(0, roleManager, true);
    }

    /// @notice Creates a uint16 array with a single group ID
    /// @param _groupId The group ID to include in the array
    /// @return groupIds Array containing the single group ID
    function _createGroupArray(uint16 _groupId) internal pure returns (uint16[] memory groupIds) {
        groupIds = new uint16[](1);
        groupIds[0] = _groupId;
    }

    /// @notice Creates the default group array (group 0)
    /// @return defaultGroup Array containing group 0
    function _createDefaultGroupArray() internal pure returns (uint16[] memory defaultGroup) {
        defaultGroup = new uint16[](1);
        defaultGroup[0] = 0;
    }

    /// @notice Helper to deploy a token via SygFactory
    /// @param _caller The address that will call deployToken
    /// @param _name Token name
    /// @param _symbol Token symbol
    /// @param _decimals Token decimals
    /// @param _tokenURI Token URI
    /// @param _groupIds Group IDs for the token
    /// @return token The deployed token address
    function _deployToken(
        address _caller,
        string memory _name,
        string memory _symbol,
        uint8 _decimals,
        string memory _tokenURI,
        uint16[] memory _groupIds
    ) internal returns (address token) {
        vm.prank(_caller);
        token = sygFactory.deployToken(_name, _symbol, _decimals, _tokenURI, _groupIds, 1 days);
    }

    /// @notice Helper to verify role assignment
    /// @param _account The account to check
    /// @param _groupIds The group IDs to check
    /// @param _role The role to check
    function _assertHasRole(address _account, uint16[] memory _groupIds, uint8 _role) internal view {
        assertTrue(sygFactory.doesUserHaveRole(_groupIds, _account, _role));
    }

    /// @notice Helper to verify lack of role assignment
    /// @param _account The account to check
    /// @param _groupIds The group IDs to check
    /// @param _role The role to check
    function _assertDoesNotHaveRole(address _account, uint16[] memory _groupIds, uint8 _role) internal view {
        assertFalse(sygFactory.doesUserHaveRole(_groupIds, _account, _role));
    }

    /// @notice Helper to verify permission
    /// @param _account The account to check
    /// @param _selector The function selector
    function _assertCanCall(address _account, bytes4 _selector) internal view {
        assertTrue(sygFactory.canCall(_account, _selector));
    }

    /// @notice Helper to get implementation address from proxy
    /// @param _proxy The proxy address
    /// @return impl The implementation address
    function _getImplementation(address _proxy) internal view returns (address impl) {
        bytes32 _slot = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;
        impl = address(uint160(uint256(vm.load(_proxy, _slot))));
    }
}

/**
 * @title MockSygTokenV1
 * @notice Mock implementation V1 for testing that implements all required SygToken functions
 */
contract MockSygTokenV1 is Initializable, UUPSTimelockUpgradeable {
    string public name;
    string public symbol;
    uint8 public decimals;
    string public tokenURI;
    address public permissionManager;
    uint256 public version;
    uint256 public totalSupply;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    mapping(address => bool) public whitelist;
    mapping(address => bool) public blacklist;

    error Unauthorized();

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    modifier onlyAdmin() {
        if (msg.sender != permissionManager) {
            revert Unauthorized();
        }
        _;
    }

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _setInitialized();
        // Set a default permission manager address for testing
        permissionManager = address(0x1234567890123456789012345678901234567890);
    }

    function initialize(
        string memory _name,
        string memory _symbol,
        uint8 _decimals,
        string memory _tokenURI,
        address _permissionManagerAddress,
        uint256 _timelockDelaySeconds
    ) public initializer {
        name = _name;
        symbol = _symbol;
        decimals = _decimals;
        tokenURI = _tokenURI;
        permissionManager = _permissionManagerAddress;
        version = 1;
        _UUPSTimelock_init(_timelockDelaySeconds);
    }

    // ERC20 functions
    function transfer(address _to, uint256 _amount) external returns (bool) {
        balanceOf[msg.sender] -= _amount;
        balanceOf[_to] += _amount;
        emit Transfer(msg.sender, _to, _amount);
        return true;
    }

    function approve(address _spender, uint256 _amount) external returns (bool) {
        allowance[msg.sender][_spender] = _amount;
        emit Approval(msg.sender, _spender, _amount);
        return true;
    }

    function transferFrom(address _from, address _to, uint256 _amount) external returns (bool) {
        allowance[_from][msg.sender] -= _amount;
        balanceOf[_from] -= _amount;
        balanceOf[_to] += _amount;
        emit Transfer(_from, _to, _amount);
        return true;
    }

    // SygToken-specific functions required by SygTokenChecker
    function getPermissionManagerAddress() external view returns (address) {
        return permissionManager;
    }

    function mint(address _to, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        // Real implementation would have access control and state changes
        _to; _amount; // suppress unused variable warnings
    }

    function burn(address _from, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        // Real implementation would have access control and state changes
        _from; _amount; // suppress unused variable warnings
    }

    function forcedTransfer(address _from, address _to, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        // Real implementation would have access control and state changes
        _from; _to; _amount; // suppress unused variable warnings
    }

    function updateWhitelist(address _user, bool _status) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        // Real implementation would have access control and state changes
        _user; _status; // suppress unused variable warnings
    }

    function updateBlacklist(address _user, bool _status) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        // Real implementation would have access control and state changes
        _user; _status; // suppress unused variable warnings
    }

    function recoverFunds(address _token, address _to, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        // Real implementation would have access control and state changes
        _token; _to; _amount; // suppress unused variable warnings
    }

    function isRoleManager(address _account) external pure returns (bool) {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _account; // suppress unused variable warning
        return true;
    }

    function isSygTokenImplementation() external pure returns (bool) {
        // Mock implementation for SygTokenChecker staticcall compatibility
        return true;
    }

    function _authorizeUpgrade(
        address _newImplementation,
        bytes memory _data
    ) internal view override onlyAdmin {}
}

/**
 * @title MockSygTokenV2
 * @notice Mock implementation V2 with additional functionality
 */
contract MockSygTokenV2 is Initializable, UUPSTimelockUpgradeable {
    string public name;
    string public symbol;
    uint8 public decimals;
    string public tokenURI;
    address public permissionManager;
    uint256 public version;
    uint256 public totalSupply;
    uint256 public newFeature;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    mapping(address => bool) public whitelist;
    mapping(address => bool) public blacklist;

    error Unauthorized();

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    modifier onlyAdmin() {
        if (msg.sender != permissionManager) {
            revert Unauthorized();
        }
        _;
    }

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _setInitialized();
        // Set a default permission manager address for testing
        permissionManager = address(0x1234567890123456789012345678901234567890);
    }

    function initialize(
        string memory _name,
        string memory _symbol,
        uint8 _decimals,
        string memory _tokenURI,
        address _permissionManagerAddress,
        uint256 _timelockDelaySeconds
    ) public initializer {
        name = _name;
        symbol = _symbol;
        decimals = _decimals;
        tokenURI = _tokenURI;
        permissionManager = _permissionManagerAddress;
        version = 2;
        _UUPSTimelock_init(_timelockDelaySeconds);
    }

    // ERC20 functions
    function transfer(address _to, uint256 _amount) external returns (bool) {
        balanceOf[msg.sender] -= _amount;
        balanceOf[_to] += _amount;
        emit Transfer(msg.sender, _to, _amount);
        return true;
    }

    function approve(address _spender, uint256 _amount) external returns (bool) {
        allowance[msg.sender][_spender] = _amount;
        emit Approval(msg.sender, _spender, _amount);
        return true;
    }

    function transferFrom(address _from, address _to, uint256 _amount) external returns (bool) {
        allowance[_from][msg.sender] -= _amount;
        balanceOf[_from] -= _amount;
        balanceOf[_to] += _amount;
        emit Transfer(_from, _to, _amount);
        return true;
    }

    // SygToken-specific functions required by SygTokenChecker
    function getPermissionManagerAddress() external view returns (address) {
        return permissionManager;
    }

    function mint(address _to, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _to; _amount; // suppress unused variable warnings
    }

    function burn(address _from, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _from; _amount; // suppress unused variable warnings
    }

    function forcedTransfer(address _from, address _to, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _from; _to; _amount; // suppress unused variable warnings
    }

    function updateWhitelist(address _user, bool _status) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _user; _status; // suppress unused variable warnings
    }

    function updateBlacklist(address _user, bool _status) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _user; _status; // suppress unused variable warnings
    }

    function recoverFunds(address _token, address _to, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _token; _to; _amount; // suppress unused variable warnings
    }

    function isRoleManager(address _account) external pure returns (bool) {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _account; // suppress unused variable warning
        return true;
    }

    function isSygTokenImplementation() external pure returns (bool) {
        // Mock implementation for SygTokenChecker staticcall compatibility
        return true;
    }

    // V2 specific functionality
    function setNewFeature(uint256 _value) external {
        newFeature = _value;
    }

    function _authorizeUpgrade(
        address _newImplementation,
        bytes memory _data
    ) internal view override onlyAdmin {}
}

/**
 * @title MockSygTokenV3
 * @notice Mock implementation V3 for multiple upgrades test
 */
contract MockSygTokenV3 is Initializable, UUPSTimelockUpgradeable {
    string public name;
    uint256 public version;
    uint256 public totalSupply;
    address public permissionManager;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    mapping(address => bool) public whitelist;
    mapping(address => bool) public blacklist;

    error Unauthorized();

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _setInitialized();
        // Set a default permission manager address for testing
        permissionManager = address(0x1234567890123456789012345678901234567890);
    }

    function initialize(
        string memory _name,
        string memory /* _symbol */,
        uint8 /* _decimals */,
        string memory /* _tokenURI */,
        address _permissionManagerAddress,
        uint256 _timelockDelaySeconds
    ) public initializer {
        name = _name;
        version = 3;
        permissionManager = _permissionManagerAddress;
        _UUPSTimelock_init(_timelockDelaySeconds);
    }

    // ERC20 functions (minimal for testing)
    function symbol() external pure returns (string memory) { return "TTK"; }
    function decimals() external pure returns (uint8) { return 18; }

    function transfer(address _to, uint256 _amount) external returns (bool) {
        balanceOf[msg.sender] -= _amount;
        balanceOf[_to] += _amount;
        emit Transfer(msg.sender, _to, _amount);
        return true;
    }

    function approve(address _spender, uint256 _amount) external returns (bool) {
        allowance[msg.sender][_spender] = _amount;
        emit Approval(msg.sender, _spender, _amount);
        return true;
    }

    function transferFrom(address _from, address _to, uint256 _amount) external returns (bool) {
        allowance[_from][msg.sender] -= _amount;
        balanceOf[_from] -= _amount;
        balanceOf[_to] += _amount;
        emit Transfer(_from, _to, _amount);
        return true;
    }

    // SygToken-specific functions required by SygTokenChecker
    function getPermissionManagerAddress() external view returns (address) {
        return permissionManager;
    }

    function mint(address _to, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _to; _amount; // suppress unused variable warnings
    }

    function burn(address _from, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _from; _amount; // suppress unused variable warnings
    }

    function forcedTransfer(address _from, address _to, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _from; _to; _amount; // suppress unused variable warnings
    }

    function updateWhitelist(address _user, bool _status) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _user; _status; // suppress unused variable warnings
    }

    function updateBlacklist(address _user, bool _status) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _user; _status; // suppress unused variable warnings
    }

    function recoverFunds(address _token, address _to, uint256 _amount) external pure {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _token; _to; _amount; // suppress unused variable warnings
    }

    function isRoleManager(address _account) external pure returns (bool) {
        // Mock implementation for SygTokenChecker staticcall compatibility
        _account; // suppress unused variable warning
        return true;
    }

    function isSygTokenImplementation() external pure returns (bool) {
        // Mock implementation for SygTokenChecker staticcall compatibility
        return true;
    }

    function _authorizeUpgrade(
        address _newImplementation,
        bytes memory _data
    ) internal view override {}
}

/**
 * @title MockSygTokenSynchronous
 * @notice Mock implementation that uses synchronous UUPS upgrades (no timelock)
 */
contract MockSygTokenSynchronous is Initializable, UUPSUpgradeable {
    string public name;
    string public symbol;
    uint8 public decimals;
    string public tokenURI;
    address public permissionManager;
    uint256 public version;
    uint256 public totalSupply;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    mapping(address => bool) public whitelist;
    mapping(address => bool) public blacklist;

    error Unauthorized();

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    modifier onlyAdmin() {
        if (msg.sender != permissionManager) {
            revert Unauthorized();
        }
        _;
    }

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _setInitialized();
        permissionManager = address(0x1234567890123456789012345678901234567890);
    }

    function initialize(
        string memory _name,
        string memory _symbol,
        uint8 _decimals,
        string memory _tokenURI,
        address _permissionManagerAddress,
        uint256 /* _timelockDelaySeconds */
    ) public initializer {
        name = _name;
        symbol = _symbol;
        decimals = _decimals;
        tokenURI = _tokenURI;
        permissionManager = _permissionManagerAddress;
        version = 1;
    }

    function transfer(address _to, uint256 _amount) external returns (bool) {
        balanceOf[msg.sender] -= _amount;
        balanceOf[_to] += _amount;
        emit Transfer(msg.sender, _to, _amount);
        return true;
    }

    function approve(address _spender, uint256 _amount) external returns (bool) {
        allowance[msg.sender][_spender] = _amount;
        emit Approval(msg.sender, _spender, _amount);
        return true;
    }

    function transferFrom(address _from, address _to, uint256 _amount) external returns (bool) {
        allowance[_from][msg.sender] -= _amount;
        balanceOf[_from] -= _amount;
        balanceOf[_to] += _amount;
        emit Transfer(_from, _to, _amount);
        return true;
    }

    function getPermissionManagerAddress() external view returns (address) {
        return permissionManager;
    }

    function mint(address _to, uint256 _amount) external pure {
        _to; _amount;
    }

    function burn(address _from, uint256 _amount) external pure {
        _from; _amount;
    }

    function forcedTransfer(address _from, address _to, uint256 _amount) external pure {
        _from; _to; _amount;
    }

    function updateWhitelist(address _user, bool _status) external pure {
        _user; _status;
    }

    function updateBlacklist(address _user, bool _status) external pure {
        _user; _status;
    }

    function recoverFunds(address _token, address _to, uint256 _amount) external pure {
        _token; _to; _amount;
    }

    function isRoleManager(address _account) external pure returns (bool) {
        _account;
        return true;
    }

    function isSygTokenImplementation() external pure returns (bool) {
        return true;
    }

    function _authorizeUpgrade(
        address _newImplementation,
        bytes memory _data
    ) internal view override onlyAdmin {}
}

/**
 * @title MockTokenWithInvalidGetImplementation
 * @notice Mock token that returns a different implementation address to simulate asynchronous upgrade behavior
 */
contract MockTokenWithInvalidGetImplementation {
    address public permissionManager;
    address private _currentImplementation;

    constructor(address _permissionManager) {
        permissionManager = _permissionManager;
        _currentImplementation = address(0x1); // Return a different address to simulate scheduled upgrade
    }

    function getImplementation() external view returns (address) {
        return _currentImplementation;
    }

    function upgradeToAndCall(address, bytes memory) external payable {
        // Don't actually change the implementation to simulate asynchronous upgrade
    }

    function getPermissionManagerAddress() external view returns (address) {
        return permissionManager;
    }

    function mint(address, uint256) external pure {}
    function burn(address, uint256) external pure {}
    function forcedTransfer(address, address, uint256) external pure {}
    function updateWhitelist(address, bool) external pure {}
    function updateBlacklist(address, bool) external pure {}
    function recoverFunds(address, address, uint256) external pure {}
    function isRoleManager(address) external pure returns (bool) { return true; }
    function getPriceFeedDecimals() external pure returns (uint8) { return 8; }
}

/**
 * @title MockSygFactory
 * @notice Mock SygFactory that bypasses authorization for testing
 */
contract MockSygFactory is SygFactory {
    function _authorizeUpgrade(address, bytes memory) internal view override {}

    /// @notice Helper to test the mock _authorizeUpgrade function
    function testMockAuthorizeUpgrade(address _newImpl, bytes memory _data) external view {
        _authorizeUpgrade(_newImpl, _data);
    }
}

/**
 * @title TestSygFactory
 * @notice Test helper contract that exposes internal SygFactory functions for testing
 */
contract TestSygFactory is SygFactory {
    function _authorizeUpgrade(address, bytes memory) internal view override {
        // Skip auth check for testing - just check that the logic doesn't revert
    }

    function exposePreUpgradeToAndCallUUPS(address _newImplementation, bytes memory _data) external {
        _preUpgradeToAndCallUUPS(_newImplementation, _data);
    }

    function exposePostUpgradeToAndCallUUPS(address _newImplementation, bytes memory _data) external {
        _postUpgradeToAndCallUUPS(_newImplementation, _data);
    }

    function exposeAuthorizeUpgrade(address _newImplementation, bytes memory _data) external view {
        _authorizeUpgrade(_newImplementation, _data);
    }
}

/**
 * @title MockSygTokenDestroyed
 * @notice Mock destroyed token implementation for testing
 */
contract MockSygTokenDestroyed {
    // Simple mock that can be used as a destroyed implementation address

    /**
     * @notice Marker function to identify SygTokenDestroyed implementations
     * @dev This function provides a reliable way to check if a contract is a SygTokenDestroyed implementation.
     * @return True, indicating this is a SygTokenDestroyed implementation
     */
    function isSygTokenDestroyedImplementation() external pure returns (bool) {
        return true;
    }
}