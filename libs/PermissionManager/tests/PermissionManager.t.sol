// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import {PermissionManager} from "libs/PermissionManager/PermissionManager.sol";
import {PermissionManagerCore} from "libs/PermissionManager/PermissionManagerCore.sol";

// Custom PermissionManager that demonstrates proper bootstrapping pattern
contract BootstrappedPermissionManager is PermissionManager {
    // Role constants
    uint8 public constant ADMIN_ROLE = 0;
    uint8 public constant USER_ROLE = 1;
    
    // Group constants
    uint8 public constant GROUP_A = 0;
    
    constructor(address _initialAdmin) {
        // Bootstrap initial permissions using internal functions during construction
        // This solves the chicken-and-egg problem by setting up permissions before
        // the requiresAuth modifiers take effect
        
        // 1. Set role permissions for management functions using setRolesPermission for initial setup
        uint8[] memory adminRole = new uint8[](1);
        adminRole[0] = ADMIN_ROLE;

        _setRolesPermission(PermissionManager.addUserRole.selector, adminRole);
        _setRolesPermission(PermissionManager.blacklistUserRole.selector, adminRole);
        _setRolesPermission(PermissionManager.resetUserRole.selector, adminRole);
        _setRolesPermission(PermissionManager.setRolesPermission.selector, adminRole);
        _setRolesPermission(PermissionManager.updateRolePermission.selector, adminRole);
        _setRolesPermission(PermissionManager.setPublicPermission.selector, adminRole);
        _setRolesPermission(PermissionManager.updatePublicPermission.selector, adminRole);
        _setRolesPermission(PermissionManager.resetUserRolesInGroup.selector, adminRole);
        _setRolesPermission(PermissionManager.resetPermissions.selector, adminRole);

        // 2. Set permission for the protected function
        _setRolesPermission(BootstrappedPermissionManager.protectedFunction.selector, adminRole);
        
        // 3. Add the initial admin to management role
        _addUserRole(GROUP_A, _initialAdmin, ADMIN_ROLE);
    }
    
    // Example protected function
    function protectedFunction() external view requiresAuth returns (bool) {
        return true;
    }
    
    function _loadApplicablePermissionGroups(
        address /*_user*/,
        bytes4 /*_functionSig*/,
        address /*_context*/
    ) internal pure override returns (uint16[] memory) {
        uint16[] memory groups = new uint16[](1);
        groups[0] = GROUP_A;
        return groups;
    }
}

// Legacy testable contract for backward compatibility with existing tests
contract TestablePermissionManager is PermissionManager {
    // Allow setting initial permissions without authorization for testing
    function bootstrap_setPublicPermission(bytes4 _functionSig) external {
        _setPublicPermission(_functionSig);
    }

    function bootstrap_updatePublicPermission(bytes4 _functionSig, bool _enabled) external {
        _updatePublicPermission(_functionSig, _enabled);
    }

    function bootstrap_addUserRole(uint16 _group, address _user, uint8 _role) external {
        _addUserRole(_group, _user, _role);
    }

    function bootstrap_setRolesPermission(bytes4 _functionSig, uint8[] memory _roleIds) external {
        _setRolesPermission(_functionSig, _roleIds);
    }

    function bootstrap_updateRolePermission(bytes4 _functionSig, uint8 _role, bool _enabled) external {
        _updateRolePermission(_functionSig, _role, _enabled);
    }
}

// Test contract that loads multiple groups for testing cross-group permissions
contract MultiGroupPermissionManager is TestablePermissionManager {
    function _loadApplicablePermissionGroups(
        address /*_user*/,
        bytes4 /*_functionSig*/,
        address /*_context*/
    ) internal pure override returns (uint16[] memory) {
        uint16[] memory groups = new uint16[](3);
        groups[0] = 0; // GROUP_A
        groups[1] = 1; // GROUP_B
        groups[2] = 2; // GROUP_C
        return groups;
    }
}

contract PermissionManagerTest is Test {
    PermissionManager internal permissionManager;
    TestablePermissionManager internal testablePermissionManager;
    BootstrappedPermissionManager internal bootstrappedPermissionManager;
    MultiGroupPermissionManager internal multiGroupPermissionManager;
    
    // Test addresses
    address internal admin = address(0x1);
    address internal user1 = address(0x2);
    address internal user2 = address(0x3);
    address internal operator = address(0x4);
    
    // Role constants
    uint8 internal constant ADMIN_ROLE = 0;
    uint8 internal constant USER_ROLE = 1;
    uint8 internal constant OPERATOR_ROLE = 2;
    
    // Group constants  
    uint16 internal constant GROUP_A = 0;
    uint16 internal constant GROUP_B = 1;
    uint16 internal constant GROUP_C = 2;
    
    uint16[] internal groupsA;
    uint16[] internal groupsB;
    uint16[] internal groupsAB;
    uint16[] internal emptyGroups;
    uint16[] internal multipleGroups;
    uint16[] internal duplicateGroups;
    
    function setUp() public {
        permissionManager = new PermissionManager();
        testablePermissionManager = new TestablePermissionManager();
        bootstrappedPermissionManager = new BootstrappedPermissionManager(admin);
        multiGroupPermissionManager = new MultiGroupPermissionManager();
        
        groupsA = new uint16[](1);
        groupsA[0] = GROUP_A;
        
        groupsB = new uint16[](1);
        groupsB[0] = GROUP_B;
        
        groupsAB = new uint16[](2);
        groupsAB[0] = GROUP_A;
        groupsAB[1] = GROUP_B;
        
        emptyGroups = new uint16[](0);
        
        multipleGroups = new uint16[](3);
        multipleGroups[0] = GROUP_A;
        multipleGroups[1] = GROUP_B;
        multipleGroups[2] = GROUP_C;
        
        duplicateGroups = new uint16[](3);
        duplicateGroups[0] = GROUP_A;
        duplicateGroups[1] = GROUP_A;
        duplicateGroups[2] = GROUP_A;
    }
    
    /* ========== VIEW FUNCTION TESTS ========== */
    
    function test_BasicViewFunctions() public view {
        // Test basic view functions with empty state
        bytes4 functionSig = bytes4(keccak256("testFunction()"));
        
        // All should return false with no permissions
        assertEq(permissionManager.getUserRolesInGroup(GROUP_A, user1), bytes32(0));
        assertFalse(permissionManager.doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
        assertFalse(permissionManager.doesUserHaveRole(groupsB, user2, USER_ROLE));
        assertFalse(permissionManager.isPublicFunction(functionSig));
        assertFalse(permissionManager.canCall(user1, functionSig));
        assertFalse(permissionManager.canCall(user2, functionSig));
    }
    
    /* ========== AUTHORIZATION TESTS ========== */
    
    function test_UnauthorizedCalls() public {
        // All state-changing functions should revert with Unauthorized when called without proper permissions
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.Unauthorized.selector));
        permissionManager.addUserRole(GROUP_A, user1, ADMIN_ROLE);
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.Unauthorized.selector));
        permissionManager.blacklistUserRole(GROUP_A, user1, ADMIN_ROLE);
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.Unauthorized.selector));
        permissionManager.resetUserRole(GROUP_A, user1, ADMIN_ROLE);
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.Unauthorized.selector));
        permissionManager.updateRolePermission(bytes4(0), ADMIN_ROLE, true);

        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.Unauthorized.selector));
        permissionManager.setPublicPermission(bytes4(0));
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.Unauthorized.selector));
        permissionManager.resetUserRolesInGroup(GROUP_A, user1);
    }
    
    /* ========== ERROR TESTS ========== */
    
    function test_EdgeCasesAndValidation() public {
        bytes4 functionSig = bytes4(keccak256("testFunction()"));
        
        // Test basic canCall without permissions
        assertFalse(permissionManager.canCall(user1, functionSig));
        
        // Test zero address
        assertFalse(permissionManager.doesUserHaveRole(groupsA, address(0), ADMIN_ROLE));
        assertEq(permissionManager.getUserRolesInGroup(GROUP_A, address(0)), bytes32(0));
        
        // Test max valid role (127)
        uint8 maxRole = 127;
        assertFalse(permissionManager.doesUserHaveRole(groupsA, user1, maxRole));
        
        // Test invalid roles
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.InvalidRoleId.selector, 200));
        permissionManager.doesUserHaveRole(groupsA, user1, 200);
    }
    
    function test_FunctionSignatureVariations() public view {
        // Test with different function signatures
        bytes4 sig1 = bytes4(keccak256("function1()"));
        bytes4 sig2 = bytes4(keccak256("function2(uint256)"));
        bytes4 sig3 = bytes4(keccak256("function3(address,bool)"));
        bytes4 sig4 = bytes4(0); // Zero signature
        
        // All should return false with no permissions configured
        assertFalse(permissionManager.canCall(user1, sig1));
        assertFalse(permissionManager.canCall(user1, sig2));
        assertFalse(permissionManager.canCall(user1, sig3));
        assertFalse(permissionManager.canCall(user1, sig4));
        
        // All should return false for public function check
        assertFalse(permissionManager.isPublicFunction(sig1));
        assertFalse(permissionManager.isPublicFunction(sig2));
        assertFalse(permissionManager.isPublicFunction(sig3));
        assertFalse(permissionManager.isPublicFunction(sig4));
    }
    
    /* ========== INTEGRATION TESTS WITH AUTHORIZATION ========== */
    
    function test_CompletePermissionWorkflow() public {
        // Test a complete workflow that exercises all major functions

        // Bootstrap - set up admin permissions for this test using setRolesPermission
        uint8[] memory adminRoleArray = new uint8[](1);
        adminRoleArray[0] = ADMIN_ROLE;

        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.addUserRole.selector, adminRoleArray);
        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.blacklistUserRole.selector, adminRoleArray);
        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.resetUserRole.selector, adminRoleArray);
        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.setRolesPermission.selector, adminRoleArray);
        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.updateRolePermission.selector, adminRoleArray);
        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.setPublicPermission.selector, adminRoleArray);
        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.updatePublicPermission.selector, adminRoleArray);
        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.resetUserRolesInGroup.selector, adminRoleArray);
        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.resetPermissions.selector, adminRoleArray);

        testablePermissionManager.bootstrap_addUserRole(GROUP_A, address(this), ADMIN_ROLE);

        // Test all state-changing functions work with proper authorization
        testablePermissionManager.addUserRole(GROUP_A, user1, USER_ROLE);
        assertTrue(testablePermissionManager.doesUserHaveRole(groupsA, user1, USER_ROLE));

        testablePermissionManager.blacklistUserRole(GROUP_A, user1, USER_ROLE);
        assertFalse(testablePermissionManager.doesUserHaveRole(groupsA, user1, USER_ROLE));

        testablePermissionManager.resetUserRole(GROUP_A, user1, USER_ROLE);
        assertFalse(testablePermissionManager.doesUserHaveRole(groupsA, user1, USER_ROLE));

        // Test role permission management with initial setup
        bytes4 roleBasedFunction = bytes4(keccak256("roleBasedLogic()"));
        uint8[] memory userOperatorRoles = new uint8[](2);
        userOperatorRoles[0] = USER_ROLE;
        userOperatorRoles[1] = OPERATOR_ROLE;
        testablePermissionManager.setRolesPermission(roleBasedFunction, userOperatorRoles);

        // Test public permission on a different function
        bytes4 publicFunction = bytes4(keccak256("publicLogic()"));
        testablePermissionManager.setPublicPermission(publicFunction);
        assertTrue(testablePermissionManager.isPublicFunction(publicFunction));

        // Test reset user roles
        testablePermissionManager.addUserRole(GROUP_A, user2, ADMIN_ROLE);
        testablePermissionManager.addUserRole(GROUP_A, user2, USER_ROLE);
        assertTrue(testablePermissionManager.doesUserHaveRole(groupsA, user2, ADMIN_ROLE));
        assertTrue(testablePermissionManager.doesUserHaveRole(groupsA, user2, USER_ROLE));

        testablePermissionManager.resetUserRolesInGroup(GROUP_A, user2);
        assertFalse(testablePermissionManager.doesUserHaveRole(groupsA, user2, ADMIN_ROLE));
        assertFalse(testablePermissionManager.doesUserHaveRole(groupsA, user2, USER_ROLE));
        assertEq(testablePermissionManager.getUserRolesInGroup(GROUP_A, user2), bytes32(0));

        // Test that public function can be called by anyone
        assertTrue(testablePermissionManager.canCall(user1, publicFunction));
        assertTrue(testablePermissionManager.canCall(user2, publicFunction));
        assertTrue(testablePermissionManager.canCall(operator, publicFunction));
    }
    
    /* ========== BOOTSTRAPPED PERMISSION MANAGER TESTS ========== */
    
    function test_BootstrappedPermissionManager_InitialSetup() public view {
        // Verify that admin has permissions set up correctly during construction
        assertTrue(bootstrappedPermissionManager.doesUserHaveRole(groupsA, admin, ADMIN_ROLE));
        
        // Verify that management functions have correct role permissions
        assertTrue(bootstrappedPermissionManager.canCall(admin, bootstrappedPermissionManager.addUserRole.selector));
        assertTrue(bootstrappedPermissionManager.canCall(admin, bootstrappedPermissionManager.blacklistUserRole.selector));
        assertTrue(bootstrappedPermissionManager.canCall(admin, bootstrappedPermissionManager.updateRolePermission.selector));
    }
    
    function test_BootstrappedPermissionManager_AdminCanManagePermissions() public {
        // Admin should be able to add other users to roles
        vm.prank(admin);
        bootstrappedPermissionManager.addUserRole(GROUP_A, user1, USER_ROLE);
        assertTrue(bootstrappedPermissionManager.doesUserHaveRole(groupsA, user1, USER_ROLE));
        
        // Admin should be able to blacklist users
        vm.prank(admin);
        bootstrappedPermissionManager.blacklistUserRole(GROUP_A, user1, USER_ROLE);
        assertFalse(bootstrappedPermissionManager.doesUserHaveRole(groupsA, user1, USER_ROLE));
        
        // Admin should be able to reset user roles
        vm.prank(admin);
        bootstrappedPermissionManager.resetUserRole(GROUP_A, user1, USER_ROLE);
        assertFalse(bootstrappedPermissionManager.doesUserHaveRole(groupsA, user1, USER_ROLE));
        
        // Admin should be able to update role permissions using updateRolePermission
        // (protectedFunction already has ADMIN_ROLE from constructor, so we add USER_ROLE)
        vm.prank(admin);
        bootstrappedPermissionManager.updateRolePermission(bootstrappedPermissionManager.protectedFunction.selector, USER_ROLE, true);

        // Admin should be able to set public permissions on a different function
        bytes4 publicFunctionSig = bytes4(keccak256("somePublicFunction()"));
        vm.prank(admin);
        bootstrappedPermissionManager.setPublicPermission(publicFunctionSig);
        assertTrue(bootstrappedPermissionManager.isPublicFunction(publicFunctionSig));
        
        // Admin should be able to add users to roles
        vm.prank(admin);
        bootstrappedPermissionManager.addUserRole(GROUP_A, user2, USER_ROLE);
        vm.prank(admin);
        bootstrappedPermissionManager.resetUserRolesInGroup(GROUP_A, user2);
        assertFalse(bootstrappedPermissionManager.doesUserHaveRole(groupsA, user2, USER_ROLE));
    }
    
    function test_BootstrappedPermissionManager_NonAdminCannotManage() public {
        // Non-admin should not be able to manage permissions
        vm.prank(user1);
        vm.expectRevert(PermissionManagerCore.Unauthorized.selector);
        bootstrappedPermissionManager.addUserRole(GROUP_A, user2, USER_ROLE);
        
        vm.prank(user1);
        vm.expectRevert(PermissionManagerCore.Unauthorized.selector);
        bootstrappedPermissionManager.blacklistUserRole(GROUP_A, user2, USER_ROLE);
        
        vm.prank(user1);
        vm.expectRevert(PermissionManagerCore.Unauthorized.selector);
        bootstrappedPermissionManager.updateRolePermission(bootstrappedPermissionManager.protectedFunction.selector, USER_ROLE, true);
        
        vm.prank(user1);
        vm.expectRevert(PermissionManagerCore.Unauthorized.selector);
        bootstrappedPermissionManager.setPublicPermission(bootstrappedPermissionManager.protectedFunction.selector);
    }
    
    function test_BootstrappedPermissionManager_ProtectedFunction() public {
        // Initially, only admin should be able to call protected function
        vm.prank(admin);
        assertTrue(bootstrappedPermissionManager.protectedFunction());
        
        vm.prank(user1);
        vm.expectRevert(PermissionManagerCore.Unauthorized.selector);
        bootstrappedPermissionManager.protectedFunction();
        
        // Admin grants permission to USER_ROLE for protected function using updateRolePermission
        // (protectedFunction already has ADMIN_ROLE from constructor)
        vm.prank(admin);
        bootstrappedPermissionManager.updateRolePermission(bootstrappedPermissionManager.protectedFunction.selector, USER_ROLE, true);
        
        // Admin adds user1 to USER_ROLE
        vm.prank(admin);
        bootstrappedPermissionManager.addUserRole(GROUP_A, user1, USER_ROLE);
        
        // Now user1 should be able to call protected function
        vm.prank(user1);
        assertTrue(bootstrappedPermissionManager.protectedFunction());
    }
    
    function test_BootstrapFunctionsCoverage() public {
        // Test bootstrap functions to achieve 100% coverage

        // Test bootstrap_addUserRole
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, user1, USER_ROLE);
        assertTrue(testablePermissionManager.doesUserHaveRole(groupsA, user1, USER_ROLE));

        // Test bootstrap_setRolesPermission (use different function than public one)
        bytes4 roleBasedSig = bytes4(keccak256("roleBasedFunction()"));
        uint8[] memory operatorRoleArray = new uint8[](1);
        operatorRoleArray[0] = OPERATOR_ROLE;
        testablePermissionManager.bootstrap_setRolesPermission(roleBasedSig, operatorRoleArray);

        // Test bootstrap_setPublicPermission on different function
        bytes4 publicSig = bytes4(keccak256("publicFunction()"));
        testablePermissionManager.bootstrap_setPublicPermission(publicSig);
        assertTrue(testablePermissionManager.isPublicFunction(publicSig));

        // Verify the public function can be called by anyone
        assertTrue(testablePermissionManager.canCall(user1, publicSig));
    }
    
    function test_GetDefaultGroupsCoverage() public {
        // Test to cover _getDefaultGroups function by calling protectedFunction
        // This will exercise the _getDefaultGroups function internally
        
        // Initially should revert (no permissions)
        vm.expectRevert(PermissionManagerCore.Unauthorized.selector);
        bootstrappedPermissionManager.protectedFunction();
        
        // Admin should be able to call it (covers _getDefaultGroups)
        vm.prank(admin);
        assertTrue(bootstrappedPermissionManager.protectedFunction());
    }
    
    function test_MultiGroupPermissions() public {
        // Test that permissions work correctly across multiple groups
        bytes4 testFunction = bytes4(keccak256("multiGroupTest()"));
        
        // Initially no permissions - should fail
        assertFalse(multiGroupPermissionManager.canCall(user1, testFunction));
        
        // Bootstrap permissions for testing
        uint8[] memory userRoleArray = new uint8[](1);
        userRoleArray[0] = USER_ROLE;
        multiGroupPermissionManager.bootstrap_setRolesPermission(testFunction, userRoleArray);
        multiGroupPermissionManager.bootstrap_addUserRole(1, user1, USER_ROLE); // Add to GROUP_B = 1
        
        // Should now have permission since multiGroupPermissionManager checks groups 0, 1, and 2
        assertTrue(multiGroupPermissionManager.canCall(user1, testFunction));
    }

    /* ========== UPDATE ROLE PERMISSION TESTS ========== */

    function test_UpdateRolePermission_AddRole() public {
        // Bootstrap initial permissions
        uint8[] memory adminRoleArray = new uint8[](1);
        adminRoleArray[0] = ADMIN_ROLE;

        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.updateRolePermission.selector, adminRoleArray);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, address(this), ADMIN_ROLE);

        // First set up initial permission with setRolesPermission
        bytes4 testFunction = bytes4(keccak256("testFunction()"));
        testablePermissionManager.bootstrap_setRolesPermission(testFunction, adminRoleArray);

        // Now use updateRolePermission to add USER_ROLE
        testablePermissionManager.updateRolePermission(testFunction, USER_ROLE, true);

        // Add user to USER_ROLE and verify they can call
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, user1, USER_ROLE);
        assertTrue(testablePermissionManager.canCall(user1, testFunction));
    }

    function test_UpdateRolePermission_RemoveRole() public {
        // Bootstrap initial permissions
        uint8[] memory roles = new uint8[](2);
        roles[0] = ADMIN_ROLE;
        roles[1] = USER_ROLE;

        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.updateRolePermission.selector, roles);

        bytes4 testFunction = bytes4(keccak256("testFunction()"));
        testablePermissionManager.bootstrap_setRolesPermission(testFunction, roles);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, address(this), ADMIN_ROLE);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, user1, USER_ROLE);

        // Verify user1 can call initially
        assertTrue(testablePermissionManager.canCall(user1, testFunction));

        // Remove USER_ROLE permission
        testablePermissionManager.updateRolePermission(testFunction, USER_ROLE, false);

        // Verify user1 can no longer call
        assertFalse(testablePermissionManager.canCall(user1, testFunction));

        // But admin can still call
        assertTrue(testablePermissionManager.canCall(address(this), testFunction));
    }

    function test_UpdateRolePermission_RevertsOnUninitializedFunction() public {
        // Bootstrap permissions
        uint8[] memory adminRoleArray = new uint8[](1);
        adminRoleArray[0] = ADMIN_ROLE;

        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.updateRolePermission.selector, adminRoleArray);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, address(this), ADMIN_ROLE);

        // Try to update permission on a function that was never initialized (not registered)
        bytes4 uninitializedFunction = bytes4(keccak256("uninitializedFunction()"));

        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.FunctionNotRegistered.selector, uninitializedFunction));
        testablePermissionManager.updateRolePermission(uninitializedFunction, USER_ROLE, true);
    }

    function test_UpdateRolePermission_RevertsWhenDisablingNonExistentPermission() public {
        // Bootstrap permissions
        uint8[] memory adminRoleArray = new uint8[](1);
        adminRoleArray[0] = ADMIN_ROLE;

        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.updateRolePermission.selector, adminRoleArray);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, address(this), ADMIN_ROLE);

        // Set up a public function
        bytes4 publicFunction = bytes4(keccak256("publicFunction()"));
        testablePermissionManager.bootstrap_setPublicPermission(publicFunction);

        // Try to remove role permission when function has no role permissions
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.FunctionHasNoPermissions.selector, publicFunction));
        testablePermissionManager.updateRolePermission(publicFunction, USER_ROLE, false);
    }

    /* ========== RESET PERMISSIONS TESTS ========== */

    function test_ResetPermissions() public {
        // Bootstrap initial setup
        uint8[] memory adminRoleArray = new uint8[](1);
        adminRoleArray[0] = ADMIN_ROLE;

        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.resetPermissions.selector, adminRoleArray);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, address(this), ADMIN_ROLE);

        // Set up some permissions
        bytes4 func1 = bytes4(keccak256("function1()"));
        bytes4 func2 = bytes4(keccak256("function2()"));

        testablePermissionManager.bootstrap_setRolesPermission(func1, adminRoleArray);
        testablePermissionManager.bootstrap_setPublicPermission(func2);

        // Verify permissions exist
        assertTrue(testablePermissionManager.canCall(address(this), func1));
        assertTrue(testablePermissionManager.isPublicFunction(func2));

        // Reset func1 permissions
        testablePermissionManager.resetPermissions(func1);

        // Verify func1 permissions are cleared but func2 is still public
        assertFalse(testablePermissionManager.canCall(address(this), func1));
        assertTrue(testablePermissionManager.isPublicFunction(func2));

        // Reset func2 permissions
        testablePermissionManager.resetPermissions(func2);

        // Verify func2 permissions are also cleared
        assertFalse(testablePermissionManager.isPublicFunction(func2));
    }

    function test_ResetPermissions_DoesNotResetUserRoles() public {
        // Bootstrap initial setup
        uint8[] memory adminRoleArray = new uint8[](1);
        adminRoleArray[0] = ADMIN_ROLE;

        bytes4 testFunc = bytes4(keccak256("testFunction()"));

        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.resetPermissions.selector, adminRoleArray);
        testablePermissionManager.bootstrap_setRolesPermission(testFunc, adminRoleArray);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, address(this), ADMIN_ROLE);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, user1, USER_ROLE);

        // Verify user roles exist
        assertTrue(testablePermissionManager.doesUserHaveRole(groupsA, address(this), ADMIN_ROLE));
        assertTrue(testablePermissionManager.doesUserHaveRole(groupsA, user1, USER_ROLE));

        // Reset permissions for testFunc
        testablePermissionManager.resetPermissions(testFunc);

        // Verify user roles are NOT cleared (only function permissions are cleared)
        assertTrue(testablePermissionManager.doesUserHaveRole(groupsA, address(this), ADMIN_ROLE));
        assertTrue(testablePermissionManager.doesUserHaveRole(groupsA, user1, USER_ROLE));
    }

    /* ========== UPDATE PUBLIC PERMISSION TESTS ========== */

    function test_UpdatePublicPermission_CanEnablePublicAccess() public {
        // Bootstrap initial setup
        uint8[] memory adminRoleArray = new uint8[](1);
        adminRoleArray[0] = ADMIN_ROLE;

        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.updatePublicPermission.selector, adminRoleArray);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, address(this), ADMIN_ROLE);

        // Set up a public function initially
        bytes4 func1 = bytes4(keccak256("function1()"));
        testablePermissionManager.bootstrap_setPublicPermission(func1);

        // Verify it's public
        assertTrue(testablePermissionManager.isPublicFunction(func1));

        // Update to disable public access
        testablePermissionManager.updatePublicPermission(func1, false);

        // Verify it's no longer public
        assertFalse(testablePermissionManager.isPublicFunction(func1));

        // Re-enable public access
        testablePermissionManager.updatePublicPermission(func1, true);

        // Verify it's public again
        assertTrue(testablePermissionManager.isPublicFunction(func1));
    }

    function test_UpdatePublicPermission_RevertsOnUnregisteredFunction() public {
        // Bootstrap initial setup
        uint8[] memory adminRoleArray = new uint8[](1);
        adminRoleArray[0] = ADMIN_ROLE;

        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.updatePublicPermission.selector, adminRoleArray);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, address(this), ADMIN_ROLE);

        // Try to update an unregistered function
        bytes4 unregisteredFunc = bytes4(keccak256("unregisteredFunction()"));

        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.FunctionNotRegistered.selector, unregisteredFunc));
        testablePermissionManager.updatePublicPermission(unregisteredFunc, true);
    }

    function test_UpdatePublicPermission_RevertsWhenDisablingFunctionWithRolePermissions() public {
        // Bootstrap initial setup
        uint8[] memory adminRoleArray = new uint8[](1);
        adminRoleArray[0] = ADMIN_ROLE;

        testablePermissionManager.bootstrap_setRolesPermission(testablePermissionManager.updatePublicPermission.selector, adminRoleArray);
        testablePermissionManager.bootstrap_addUserRole(GROUP_A, address(this), ADMIN_ROLE);

        // Set up a function with role permissions
        bytes4 func1 = bytes4(keccak256("function1()"));
        testablePermissionManager.bootstrap_setRolesPermission(func1, adminRoleArray);

        // Add another role to it
        testablePermissionManager.bootstrap_updateRolePermission(func1, USER_ROLE, true);

        // Try to disable public access (should revert because function has role permissions)
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.FunctionHasRolePermissions.selector, func1));
        testablePermissionManager.updatePublicPermission(func1, false);
    }
}
