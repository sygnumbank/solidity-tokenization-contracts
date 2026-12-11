// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import {Permissioned} from "libs/Permissioned/Permissioned.sol";
import {PermissionedCore} from "libs/Permissioned/PermissionedCore.sol";

contract MockPermissionManager {
    // Maps addresses to function selectors to groups to permissions
    mapping(address => mapping(bytes4 => mapping(uint16 => bool))) private _permissions;

    function setPermission(address _caller, bytes4 _functionSig, uint16 _group, bool _canCall) external {
        _permissions[_caller][_functionSig][_group] = _canCall;
    }

    // New signature without groups parameter
    function canCall(address _caller, bytes4 _functionSig) external view returns (bool) {
        // Default to checking group 0 for simplicity in tests
        return _permissions[_caller][_functionSig][0];
    }
}

contract TestPermissioned is Permissioned {
    uint256 public counter;

    constructor(address _permissionManagerAddress) {
        _permissioned_init(_permissionManagerAddress);
    }

    function incrementCounter() external requiresAuth {
        counter++;
    }

    function getCounter() external view returns (uint256) {
        return counter;
    }

    function updatePermissionManager(address _newPermissionManagerAddress) external requiresAuth {
        _setPermissionManagerAddress(_newPermissionManagerAddress);
    }

    // Empty function to test the modifier directly
    function testRequiresAuthModifier() external requiresAuth {
        // Empty function just to test the modifier
    }
}

contract TestPermissionedWithCustomGroups is Permissioned {
    uint256 public counter;

    constructor(address _permissionManagerAddress) {
        _permissioned_init(_permissionManagerAddress);
    }

    function incrementCounter() external requiresAuth {
        counter++;
    }

    function getCounter() external view returns (uint256) {
        return counter;
    }
}

// Permission manager that always reverts
contract FailingPermissionManager {
    function canCall(address, bytes4) external pure {
        revert("Always fail");
    }
}

// Permission manager that returns false
contract FalseReturningPermissionManager {
    function canCall(address, bytes4) external pure returns (bool) {
        return false;
    }
}

// Contract with no canCall function
contract NonPermissionManager {
    // No canCall function - will cause staticcall to fail
}

// Configurable permission manager for testing different paths
contract ConfigurablePermissionManager {
    bool public shouldRevert;
    bool public returnValue;

    constructor(bool _shouldRevert, bool _returnValue) {
        shouldRevert = _shouldRevert;
        returnValue = _returnValue;
    }

    function canCall(address, bytes4) external view returns (bool) {
        if (shouldRevert) {
            revert("Custom revert");
        }
        return returnValue;
    }
}

// ====== Additional contracts for public setPermissionManagerAddress tests ======
contract SimplePermissionManager {
    mapping(address => mapping(bytes4 => mapping(uint16 => bool))) public perms;

    function setPermission(address who, bytes4 sig, uint16 group, bool allowed) external {
        perms[who][sig][group] = allowed;
    }

    function canCall(address who, bytes4 sig) external view returns (bool) {
        // Check group 0 by default
        return perms[who][sig][0];
    }
}

contract PermissionedPublic is Permissioned {
    constructor(address mgr) { 
        _permissioned_init(mgr); 
    }
}

contract PermissionedTest is Test {
    MockPermissionManager public mockPermissionManager;
    TestPermissioned public testPermissioned;
    
    address public admin = address(1);
    address public unauthorized = address(2);

    bytes4 public incrementCounterSelector = bytes4(keccak256("incrementCounter()"));
    bytes4 public updatePermissionManagerSelector = bytes4(keccak256("updatePermissionManager(address)"));
    bytes4 public testRequiresAuthModifierSelector = bytes4(keccak256("testRequiresAuthModifier()"));
    bytes4 public setPermissionManagerAddressSelector = bytes4(keccak256("setPermissionManagerAddress(address)"));

    FailingPermissionManager public failingManager;
    FalseReturningPermissionManager public falseManager;
    NonPermissionManager public nonManager;
    
    ConfigurablePermissionManager public configManager;

    // For PermissionedPublic tests
    SimplePermissionManager public simpleMgr;
    PermissionedPublic public permPublic;

    function setUp() public {
        mockPermissionManager = new MockPermissionManager();
        testPermissioned = new TestPermissioned(address(mockPermissionManager));
        
        // Set permissions for the admin in group 0 (default group)
        mockPermissionManager.setPermission(admin, incrementCounterSelector, 0, true);
        mockPermissionManager.setPermission(admin, updatePermissionManagerSelector, 0, true);
        mockPermissionManager.setPermission(admin, testRequiresAuthModifierSelector, 0, true);
        
        failingManager = new FailingPermissionManager();
        falseManager = new FalseReturningPermissionManager();
        nonManager = new NonPermissionManager();
        // Initialize with no revert and true return value
        configManager = new ConfigurablePermissionManager(false, true);
        
        // For PermissionedPublic tests
        simpleMgr = new SimplePermissionManager();
        permPublic = new PermissionedPublic(address(simpleMgr));
        simpleMgr.setPermission(admin, setPermissionManagerAddressSelector, 0, true);
    }
    
    function testSetPermissionManagerAddress_Public_Authorized() public {
        // admin is authorized to call setPermissionManagerAddress
        vm.prank(admin);
        permPublic.setPermissionManagerAddress(address(0x1234));
        assertEq(permPublic.getPermissionManagerAddress(), address(0x1234));
    }

    function testSetPermissionManagerAddress_Public_Unauthorized() public {
        // unauthorized should revert
        vm.prank(unauthorized);
        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        permPublic.setPermissionManagerAddress(address(0x5678));
    }
    
    function testGetPermissionManagerAddress_Public() public view {
        // Should return the address of the permission manager set in setUp
        assertEq(permPublic.getPermissionManagerAddress(), address(simpleMgr));
    }
    
    // Tests contract initialization
    function testInitialization() public view {
        assertEq(testPermissioned.getPermissionManagerAddress(), address(mockPermissionManager));
    }
    
    // Tests successful authorization
    function testSuccessfulAuthorization() public {
        vm.prank(admin);
        testPermissioned.incrementCounter();
        assertEq(testPermissioned.counter(), 1);
    }

    // Tests unauthorized access
    function test_RevertWhen_Unauthorized() public {
        vm.prank(unauthorized);
        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        testPermissioned.incrementCounter();
    }
    
    // Tests changing the permission manager
    function testChangePermissionManager() public {
        MockPermissionManager newPermissionManager = new MockPermissionManager();

        vm.startPrank(admin);
        testPermissioned.updatePermissionManager(address(newPermissionManager));
        assertEq(testPermissioned.getPermissionManagerAddress(), address(newPermissionManager));

        // Should fail with new manager (permissions not set)
        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        testPermissioned.incrementCounter();

        // Set permission and try again
        newPermissionManager.setPermission(admin, incrementCounterSelector, 0, true);
        testPermissioned.incrementCounter();
        assertEq(testPermissioned.counter(), 1);

        vm.stopPrank();
    }
    
    // Tests non-protected function access
    function testNonProtectedFunction() public {
        vm.prank(unauthorized);
        uint256 counterValue = testPermissioned.getCounter();
        assertEq(counterValue, 0);
    }
    
    // Tests when staticcall fails
    function testStaticCallFailure() public {
        vm.startPrank(admin);
        testPermissioned.updatePermissionManager(address(failingManager));
        vm.stopPrank();

        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        testPermissioned.incrementCounter();
    }

    // Tests when canCall returns false
    function testCanCallReturnsFalse() public {
        vm.startPrank(admin);
        testPermissioned.updatePermissionManager(address(falseManager));
        vm.stopPrank();

        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        testPermissioned.incrementCounter();
    }

    // Tests with missing canCall function
    function testNonExistentCanCall() public {
        vm.startPrank(admin);
        testPermissioned.updatePermissionManager(address(nonManager));
        vm.stopPrank();

        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        testPermissioned.incrementCounter();
    }

    // Tests the requiresAuth modifier directly
    function testRequiresAuthModifier() public {
        // Test successful case
        vm.prank(admin);
        testPermissioned.testRequiresAuthModifier();

        // Test failure case
        vm.prank(unauthorized);
        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        testPermissioned.testRequiresAuthModifier();
    }

    // Tests configurable manager that returns true
    function testConfigurableSuccessManager() public {
        // Test a manager that returns true
        ConfigurablePermissionManager successManager = new ConfigurablePermissionManager(false, true);

        // Test integration with Permissioned
        vm.startPrank(admin);
        testPermissioned.updatePermissionManager(address(successManager));
        testPermissioned.incrementCounter();
        assertEq(testPermissioned.counter(), 1);
        vm.stopPrank();
    }

    // Tests configurable manager that reverts
    function testConfigurableRevertManager() public {
        // Test a manager that reverts
        ConfigurablePermissionManager revertingManager = new ConfigurablePermissionManager(true, false);

        // Test integration with Permissioned
        vm.startPrank(admin);
        testPermissioned.updatePermissionManager(address(revertingManager));
        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        testPermissioned.incrementCounter();
        vm.stopPrank();
    }

    // Tests configurable manager that returns false
    function testConfigurableFalseManager() public {
        // Test a manager that returns false
        ConfigurablePermissionManager falseReturnManager = new ConfigurablePermissionManager(false, false);

        // Test integration with Permissioned
        vm.startPrank(admin);
        testPermissioned.updatePermissionManager(address(falseReturnManager));
        vm.expectRevert(PermissionedCore.Unauthorized.selector);
        testPermissioned.incrementCounter();
        vm.stopPrank();
    }

    // Tests group functionality
    function testGroupBasedAuthorization() public {
        TestPermissionedWithCustomGroups groupedPermissioned = new TestPermissionedWithCustomGroups(address(mockPermissionManager));

        // Admin has permission for group 0, so this should succeed
        vm.prank(admin);
        groupedPermissioned.incrementCounter();
        uint256 counterAfterFirst = groupedPermissioned.getCounter();
        assertEq(counterAfterFirst, 1);
    }
}
