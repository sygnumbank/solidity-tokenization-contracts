// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import {PermissionManagerCore} from "libs/PermissionManager/PermissionManagerCore.sol";

// Mock implementation of PermissionManagerCore for testing
contract TestPermissionManagerCore is PermissionManagerCore {
    // Function that requires authorization with groups
    function protectedFunction() external view requiresAuth returns (bool) {
        return true;
    }
    
    // Override to provide test groups
    function _loadApplicablePermissionGroups(
        address /*_user*/,
        bytes4 /*_functionSig*/,
        address /*_context*/
    ) internal pure override returns (uint16[] memory) {
        uint16[] memory groups = new uint16[](2);
        groups[0] = 0;
        groups[1] = 1;
        return groups;
    }
    
    // Public helper function to return test groups for testing
    function getTestGroups() public pure returns (uint16[] memory) {
        uint16[] memory groups = new uint16[](2);
        groups[0] = 0;
        groups[1] = 1;
        return groups;
    }
    
    // Expose internal functions for testing
    function exposed_isUserBlacklistedForRole(uint16[] memory _groups, address _user, uint8 _role) external view returns (bool) {
        return _isUserBlacklistedForRole(_groups, _user, _role);
    }
    
    function exposed_doesUserHaveRole(uint16[] memory _groups, address _user, uint8 _role) external view returns (bool) {
        return _doesUserHaveRole(_groups, _user, _role);
    }
    
    function exposed_doesRoleHavePermission(uint8 _role, bytes4 _functionSig) external view returns (bool) {
        return _doesRoleHavePermission(_role, _functionSig);
    }
    
    function exposed_setPublicPermission(bytes4 _functionSig) external {
        _setPublicPermission(_functionSig);
    }

    function exposed_updatePublicPermission(bytes4 _functionSig, bool _enabled) external {
        _updatePublicPermission(_functionSig, _enabled);
    }
    
    function exposed_addUserRole(uint16 _group, address _user, uint8 _role) external {
        _addUserRole(_group, _user, _role);
    }
    
    function exposed_blacklistUserRole(uint16 _group, address _user, uint8 _role) external {
        _blacklistUserRole(_group, _user, _role);
    }
    
    function exposed_resetUserRole(uint16 _group, address _user, uint8 _role) external {
        _resetUserRole(_group, _user, _role);
    }
    
    function exposed_setRolesPermission(bytes4 _functionSig, uint8[] memory _roleIds) external {
        _setRolesPermission(_functionSig, _roleIds);
    }

    // Convenience wrapper for single role initialization
    function exposed_setRolePermission(bytes4 _functionSig, uint8 _role, bool _enabled) external {
        if (_enabled) {
            uint8[] memory roles = new uint8[](1);
            roles[0] = _role;
            _setRolesPermission(_functionSig, roles);
        } else {
            // For disabling, use updateRolePermission
            _updateRolePermission(_functionSig, _role, false);
        }
    }

    function exposed_updateRolePermission(bytes4 _functionSig, uint8 _role, bool _enabled) external {
        _updateRolePermission(_functionSig, _role, _enabled);
    }

    function exposed_resetUserRolesInGroup(uint16 _group, address _user) external {
        _resetUserRolesInGroup(_group, _user);
    }
    
    function exposed_getUserRolesInGroup(uint16 _group, address _user) external view returns (bytes32) {
        return _getUserRolesInGroup(_group, _user);
    }
    
    function exposed_canCall(address _user, bytes4 _functionSig, uint16[] memory _groups) external view returns (bool) {
        return _canCall(_user, _functionSig, _groups);
    }
    
    function exposed_getFunctionRoles(bytes4 _functionSig) external view returns (bytes32) {
        return _getFunctionRoles(_functionSig);
    }
    
    function exposed_isPublicFunction(bytes4 _functionSig) external view returns (bool) {
        return _isPublicFunction(_functionSig);
    }
}

contract PermissionManagerCoreTest is Test {
    TestPermissionManagerCore internal testPermissionManager;
    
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
    
    function setUp() public {
        testPermissionManager = new TestPermissionManagerCore();
        groupsA = new uint16[](1);
        groupsA[0] = GROUP_A;
    }
    
    /* ========== OPTIMIZED AUTHORIZATION TESTS ========== */
    
    function test_OptimizedRoleBasedAccess() public {
        bytes4 functionSig = testPermissionManager.protectedFunction.selector;
        uint16[] memory groups = testPermissionManager.getTestGroups(); // [GROUP_A, GROUP_B]
        
        // Set role permission for function (now uses 2-bit pattern)
        testPermissionManager.exposed_setRolePermission(functionSig, ADMIN_ROLE, true);
        
        // Verify function roles bitmap uses 2-bit pattern
        bytes32 functionRoles = testPermissionManager.exposed_getFunctionRoles(functionSig);
        // ADMIN_ROLE (0) should be at bit position 0 (0 * 2 + 0)
        assertTrue((uint256(functionRoles) >> 0) & 1 != 0, "Admin role should be set at bit 0");
        
        // User without role should not have access
        assertFalse(testPermissionManager.exposed_canCall(user1, functionSig, groups));
        
        // Whitelist user for admin role in GROUP_A
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, ADMIN_ROLE);
        
        // User should now have access
        assertTrue(testPermissionManager.exposed_canCall(user1, functionSig, groups));
    }
    
    function test_OptimizedBlacklistBlocksAccess() public {
        bytes4 functionSig = testPermissionManager.protectedFunction.selector;
        uint16[] memory groups = testPermissionManager.getTestGroups(); // [GROUP_A, GROUP_B]
        
        // Set role permission for function
        testPermissionManager.exposed_setRolePermission(functionSig, ADMIN_ROLE, true);
        
        // Whitelist user in GROUP_A
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, ADMIN_ROLE);
        assertTrue(testPermissionManager.exposed_canCall(user1, functionSig, groups));
        
        // Blacklist user in GROUP_B
        testPermissionManager.exposed_blacklistUserRole(GROUP_B, user1, ADMIN_ROLE);
        
        // User should now be blocked (blacklist wins across all groups)
        assertFalse(testPermissionManager.exposed_canCall(user1, functionSig, groups));
    }
    
    function test_OptimizedMultipleRolesAccess() public {
        bytes4 functionSig = testPermissionManager.protectedFunction.selector;
        uint16[] memory groups = testPermissionManager.getTestGroups(); // [GROUP_A, GROUP_B]

        // Set multiple role permissions for function at once
        uint8[] memory roles = new uint8[](2);
        roles[0] = ADMIN_ROLE;
        roles[1] = USER_ROLE;
        testPermissionManager.exposed_setRolesPermission(functionSig, roles);
        
        // Verify function roles bitmap has both roles set
        bytes32 functionRoles = testPermissionManager.exposed_getFunctionRoles(functionSig);
        assertTrue((uint256(functionRoles) >> 0) & 1 != 0, "Admin role should be set");
        assertTrue((uint256(functionRoles) >> 2) & 1 != 0, "User role should be set at bit 2");
        
        // User without any roles should not have access
        assertFalse(testPermissionManager.exposed_canCall(user1, functionSig, groups));
        
        // Whitelist user for USER_ROLE only in GROUP_A
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, USER_ROLE);
        
        // User should have access (has one of the required roles)
        assertTrue(testPermissionManager.exposed_canCall(user1, functionSig, groups));
        
        // Blacklist user for USER_ROLE in GROUP_B
        testPermissionManager.exposed_blacklistUserRole(GROUP_B, user1, USER_ROLE);
        
        // User should be blocked (blacklisted for required role)
        assertFalse(testPermissionManager.exposed_canCall(user1, functionSig, groups));
    }
    
    function test_OptimizedComplexScenario() public {
        bytes4 functionSig = testPermissionManager.protectedFunction.selector;
        uint16[] memory groups = new uint16[](3);
        groups[0] = GROUP_A;
        groups[1] = GROUP_B;
        groups[2] = GROUP_C;
        
        // Set function to require ADMIN_ROLE OR OPERATOR_ROLE
        uint8[] memory roles = new uint8[](2);
        roles[0] = ADMIN_ROLE;
        roles[1] = OPERATOR_ROLE;
        testPermissionManager.exposed_setRolesPermission(functionSig, roles);
        
        // User setup: whitelist for ADMIN in GROUP_A, blacklist for OPERATOR in GROUP_B, whitelist for OPERATOR in GROUP_C
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, ADMIN_ROLE);
        testPermissionManager.exposed_blacklistUserRole(GROUP_B, user1, OPERATOR_ROLE);
        testPermissionManager.exposed_addUserRole(GROUP_C, user1, OPERATOR_ROLE);
        
        // User should be blocked because they are blacklisted for OPERATOR in GROUP_B (even though whitelisted for ADMIN in GROUP_A)
        assertFalse(testPermissionManager.exposed_canCall(user1, functionSig, groups));
        
        // Reset blacklist from GROUP_B
        testPermissionManager.exposed_resetUserRole(GROUP_B, user1, OPERATOR_ROLE);
        
        // Now user should have access (whitelisted for ADMIN in GROUP_A, no blacklists)
        assertTrue(testPermissionManager.exposed_canCall(user1, functionSig, groups));
    }
    
    /* ========== BASIC ROLE MANAGEMENT TESTS ========== */
    
    function test_AddUserRole() public {
        // Initially user should not have role
        assertFalse(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
        
        // Add user to role
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, ADMIN_ROLE);
        
        // User should now have role
        assertFalse(testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, ADMIN_ROLE));
        assertTrue(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
    }
    
    function test_BlacklistUserRole() public {
        // Initially user should not be blacklisted
        assertFalse(testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, ADMIN_ROLE));
        
        // Blacklist user for role
        testPermissionManager.exposed_blacklistUserRole(GROUP_A, user1, ADMIN_ROLE);
        
        // User should now be blacklisted
        assertTrue(testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, ADMIN_ROLE));
        assertFalse(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
    }
    
    function test_PublicFunctionAccess() public {
        bytes4 functionSig = testPermissionManager.protectedFunction.selector;

        // Set function as public
        testPermissionManager.exposed_setPublicPermission(functionSig);

        // Any user should be able to call it
        uint16[] memory groups = testPermissionManager.getTestGroups();
        assertTrue(testPermissionManager.exposed_canCall(user1, functionSig, groups));
        assertTrue(testPermissionManager.exposed_canCall(user2, functionSig, groups));
    }
    
    function test_ResetUserRole() public {
        // Add user first
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, ADMIN_ROLE);
        assertTrue(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
        
        // Reset role
        testPermissionManager.exposed_resetUserRole(GROUP_A, user1, ADMIN_ROLE);
        
        // User should no longer have the role
        assertFalse(testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, ADMIN_ROLE));
        assertFalse(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
    }
    
    function test_ResetUserRolesInGroup() public {
        // Give user multiple roles
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, ADMIN_ROLE);
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, USER_ROLE);
        testPermissionManager.exposed_blacklistUserRole(GROUP_A, user1, OPERATOR_ROLE);
        
        // Verify roles are set
        assertTrue(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
        assertTrue(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, USER_ROLE));
        assertTrue(testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, OPERATOR_ROLE));
        
        // Reset all roles
        testPermissionManager.exposed_resetUserRolesInGroup(GROUP_A, user1);
        
        // All roles should be cleared
        assertFalse(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
        assertFalse(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, USER_ROLE));
        assertFalse(testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, OPERATOR_ROLE));
        
        // User roles bitmap should be zero
        assertEq(testPermissionManager.exposed_getUserRolesInGroup(GROUP_A, user1), bytes32(0));
    }
    
    function test_RolePermissionManagement() public {
        bytes4 functionSig = bytes4(keccak256("testFunction()"));
        
        // Initially role should not have permission
        assertFalse(testPermissionManager.exposed_doesRoleHavePermission(ADMIN_ROLE, functionSig));
        
        // Set role permission
        testPermissionManager.exposed_setRolePermission(functionSig, ADMIN_ROLE, true);
        
        // Role should now have permission
        assertTrue(testPermissionManager.exposed_doesRoleHavePermission(ADMIN_ROLE, functionSig));
        
        // Revoke permission
        testPermissionManager.exposed_setRolePermission(functionSig, ADMIN_ROLE, false);
        
        // Role should no longer have permission
        assertFalse(testPermissionManager.exposed_doesRoleHavePermission(ADMIN_ROLE, functionSig));
    }
    
    function test_PublicPermissionManagement() public {
        bytes4 functionSig = bytes4(keccak256("testFunction()"));

        // Initially function should not be public
        assertFalse(testPermissionManager.exposed_isPublicFunction(functionSig));

        // Set function as public (initial registration)
        testPermissionManager.exposed_setPublicPermission(functionSig);

        // Function should now be public
        assertTrue(testPermissionManager.exposed_isPublicFunction(functionSig));

        // Update to disable public access
        testPermissionManager.exposed_updatePublicPermission(functionSig, false);

        // Function should no longer be public
        assertFalse(testPermissionManager.exposed_isPublicFunction(functionSig));
    }
    
    function test_CanCallWithEmptyGroups() public view {
        bytes4 functionSig = testPermissionManager.protectedFunction.selector;
        uint16[] memory emptyGroups = new uint16[](0);
        
        // Should return false for empty groups array
        assertFalse(testPermissionManager.exposed_canCall(user1, functionSig, emptyGroups));
    }
    
    function test_CanCallWithNoFunctionRoles() public view {
        bytes4 functionSig = bytes4(keccak256("nonExistentFunction()"));
        uint16[] memory groups = testPermissionManager.getTestGroups();
        
        // Should return false when function has no roles configured
        assertFalse(testPermissionManager.exposed_canCall(user1, functionSig, groups));
    }
    
    function test_CanCallWithNoUserRoles() public {
        bytes4 functionSig = testPermissionManager.protectedFunction.selector;
        uint16[] memory groups = testPermissionManager.getTestGroups();
        
        // Set role permission for function
        testPermissionManager.exposed_setRolePermission(functionSig, ADMIN_ROLE, true);
        
        // User without any roles should not have access
        assertFalse(testPermissionManager.exposed_canCall(user1, functionSig, groups));
    }
    
    /* ========== ERROR TESTS ========== */
    
    function test_InvalidRoleId() public {
        // Role must be < 128 (MAX_ROLES_PER_GROUP)
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.InvalidRoleId.selector, 128));
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, 128);
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.InvalidRoleId.selector, 255));
        testPermissionManager.exposed_blacklistUserRole(GROUP_A, user1, 255);
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.InvalidRoleId.selector, 200));
        testPermissionManager.exposed_setRolePermission(bytes4(0), 200, true);
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.InvalidRoleId.selector, 128));
        testPermissionManager.exposed_resetUserRole(GROUP_A, user1, 128);
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.InvalidRoleId.selector, 150));
        testPermissionManager.exposed_doesRoleHavePermission(150, bytes4(0));
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.InvalidRoleId.selector, 200));
        testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, 200);
        
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.InvalidRoleId.selector, 255));
        testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, 255);
    }
    
    function test_RequiresAuthModifier() public {
        // Test that protected function reverts when user has no access
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.Unauthorized.selector));
        testPermissionManager.protectedFunction();
        
        // Give user access
        bytes4 functionSig = testPermissionManager.protectedFunction.selector;
        testPermissionManager.exposed_setRolePermission(functionSig, ADMIN_ROLE, true);
        testPermissionManager.exposed_addUserRole(GROUP_A, address(this), ADMIN_ROLE);
        
        // Now should work
        assertTrue(testPermissionManager.protectedFunction());
    }
    
    function test_AddOverridesBlacklist() public {
        // First blacklist user
        testPermissionManager.exposed_blacklistUserRole(GROUP_A, user1, ADMIN_ROLE);
        assertTrue(testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, ADMIN_ROLE));
        assertFalse(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
        
        // Then add user (should clear blacklist)
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, ADMIN_ROLE);
        assertTrue(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
        assertFalse(testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, ADMIN_ROLE));
    }
    
    function test_BlacklistOverridesAdd() public {
        // First add user
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, ADMIN_ROLE);
        assertTrue(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
        assertFalse(testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, ADMIN_ROLE));

        // Then blacklist user (should clear whitelist)
        testPermissionManager.exposed_blacklistUserRole(GROUP_A, user1, ADMIN_ROLE);
        assertTrue(testPermissionManager.exposed_isUserBlacklistedForRole(groupsA, user1, ADMIN_ROLE));
        assertFalse(testPermissionManager.exposed_doesUserHaveRole(groupsA, user1, ADMIN_ROLE));
    }

    /* ========== UPDATE ROLE PERMISSION TESTS (covered in PermissionManager.t.sol) ========== */
    // Note: Comprehensive tests for updateRolePermission are in PermissionManager.t.sol
    // These include: add role, remove role, revert on uninitialized function, revert on public function

    /* ========== ADDITIONAL COVERAGE TESTS ========== */

    function test_SetPublicPermission_RevertsOnExistingRolePermissions() public {
        bytes4 functionSig = bytes4(keccak256("testFunction()"));

        // Set role permission first
        testPermissionManager.exposed_setRolePermission(functionSig, ADMIN_ROLE, true);

        // Try to set as public - should revert since already registered
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.FunctionAlreadyRegistered.selector, functionSig));
        testPermissionManager.exposed_setPublicPermission(functionSig);
    }

    function test_SetRolesPermission_RevertsOnExistingPermissions() public {
        bytes4 functionSig = bytes4(keccak256("testFunction()"));

        // Set initial permissions
        uint8[] memory roles = new uint8[](1);
        roles[0] = ADMIN_ROLE;
        testPermissionManager.exposed_setRolesPermission(functionSig, roles);

        // Try to set permissions again - should revert since already registered
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.FunctionAlreadyRegistered.selector, functionSig));
        testPermissionManager.exposed_setRolesPermission(functionSig, roles);
    }

    function test_SetRolesPermission_RevertsOnPublicFunction() public {
        bytes4 functionSig = bytes4(keccak256("testFunction()"));

        // Set function as public first
        testPermissionManager.exposed_setPublicPermission(functionSig);

        // Try to set role permissions - should revert since already registered
        uint8[] memory roles = new uint8[](1);
        roles[0] = ADMIN_ROLE;
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.FunctionAlreadyRegistered.selector, functionSig));
        testPermissionManager.exposed_setRolesPermission(functionSig, roles);
    }

    function test_UpdateRolePermission() public {
        // Test the _updateRolePermission function for enabling/disabling permissions
        bytes4 functionSig = bytes4(keccak256("testFunction()"));

        // First set up initial permissions using setRolesPermission
        testPermissionManager.exposed_setRolePermission(functionSig, ADMIN_ROLE, true);

        // Now test the _updateRolePermission function for enabling permissions
        testPermissionManager.exposed_updateRolePermission(functionSig, USER_ROLE, true);

        // Verify USER_ROLE permission was set
        assertTrue(testPermissionManager.exposed_doesRoleHavePermission(USER_ROLE, functionSig));

        // Test disabling with updateRolePermission
        testPermissionManager.exposed_updateRolePermission(functionSig, USER_ROLE, false);

        // Verify permission was removed
        assertFalse(testPermissionManager.exposed_doesRoleHavePermission(USER_ROLE, functionSig));
    }

    function test_SetRolesPermission_RevertsOnEmptyArray() public {
        // Test line 389: empty roles array should revert
        bytes4 functionSig = bytes4(keccak256("testFunction()"));
        uint8[] memory emptyRoles = new uint8[](0);

        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.EmptyRolesArray.selector));
        testPermissionManager.exposed_setRolesPermission(functionSig, emptyRoles);
    }

    function test_UpdateRolePermission_RevertsOnInvalidRoleId() public {
        // Test line 432: role >= MAX_ROLES_PER_GROUP should revert
        bytes4 functionSig = bytes4(keccak256("testFunction()"));

        // First set up initial permissions
        testPermissionManager.exposed_setRolePermission(functionSig, ADMIN_ROLE, true);

        // Try to update with invalid role ID (128 or higher)
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.InvalidRoleId.selector, 128));
        testPermissionManager.exposed_updateRolePermission(functionSig, 128, true);

        // Also test with 255
        vm.expectRevert(abi.encodeWithSelector(PermissionManagerCore.InvalidRoleId.selector, 255));
        testPermissionManager.exposed_updateRolePermission(functionSig, 255, true);
    }

    function test_SetRolesPermission_WithDuplicateRoleIds() public {
        // Test that duplicate role IDs in the array are handled correctly (idempotent)
        bytes4 functionSig = bytes4(keccak256("testFunction()"));
        uint16[] memory groups = testPermissionManager.getTestGroups();

        // Set permissions with duplicate role IDs
        uint8[] memory rolesWithDuplicates = new uint8[](5);
        rolesWithDuplicates[0] = ADMIN_ROLE;
        rolesWithDuplicates[1] = USER_ROLE;
        rolesWithDuplicates[2] = ADMIN_ROLE; // Duplicate
        rolesWithDuplicates[3] = USER_ROLE;  // Duplicate
        rolesWithDuplicates[4] = OPERATOR_ROLE;

        testPermissionManager.exposed_setRolesPermission(functionSig, rolesWithDuplicates);

        // Verify all three unique roles have permission
        assertTrue(testPermissionManager.exposed_doesRoleHavePermission(ADMIN_ROLE, functionSig));
        assertTrue(testPermissionManager.exposed_doesRoleHavePermission(USER_ROLE, functionSig));
        assertTrue(testPermissionManager.exposed_doesRoleHavePermission(OPERATOR_ROLE, functionSig));

        // Verify users with these roles can call
        testPermissionManager.exposed_addUserRole(GROUP_A, user1, ADMIN_ROLE);
        testPermissionManager.exposed_addUserRole(GROUP_A, user2, USER_ROLE);
        testPermissionManager.exposed_addUserRole(GROUP_A, operator, OPERATOR_ROLE);

        assertTrue(testPermissionManager.exposed_canCall(user1, functionSig, groups));
        assertTrue(testPermissionManager.exposed_canCall(user2, functionSig, groups));
        assertTrue(testPermissionManager.exposed_canCall(operator, functionSig, groups));

        // Verify the function roles bitmap is correct (should only have each role set once)
        bytes32 functionRoles = testPermissionManager.exposed_getFunctionRoles(functionSig);

        // Check ADMIN_ROLE (role 0) - bits 0 and 1 should be set
        assertTrue((uint256(functionRoles) >> 0) & 1 != 0, "Admin whitelist bit should be set");
        assertTrue((uint256(functionRoles) >> 1) & 1 != 0, "Admin blacklist bit should be set");

        // Check USER_ROLE (role 1) - bits 2 and 3 should be set
        assertTrue((uint256(functionRoles) >> 2) & 1 != 0, "User whitelist bit should be set");
        assertTrue((uint256(functionRoles) >> 3) & 1 != 0, "User blacklist bit should be set");

        // Check OPERATOR_ROLE (role 2) - bits 4 and 5 should be set
        assertTrue((uint256(functionRoles) >> 4) & 1 != 0, "Operator whitelist bit should be set");
        assertTrue((uint256(functionRoles) >> 5) & 1 != 0, "Operator blacklist bit should be set");
    }
}
