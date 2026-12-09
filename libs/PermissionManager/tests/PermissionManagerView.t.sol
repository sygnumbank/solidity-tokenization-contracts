// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import {PermissionManagerView} from "libs/PermissionManager/PermissionManagerView.sol";

// Mock implementation of PermissionManagerView for testing
contract TestPermissionManagerView is PermissionManagerView {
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

    // Helper functions to setup test data (expose internal functions for testing)
    function setupTestData(uint16 _group, address _user, uint8 _role) external {
        _addUserRole(_group, _user, _role);
    }

    function setupBlacklist(uint16 _group, address _user, uint8 _role) external {
        _blacklistUserRole(_group, _user, _role);
    }

    function setupRolePermission(uint8 _role, bytes4 _functionSig, bool _enabled) external {
        if (_enabled) {
            uint8[] memory roles = new uint8[](1);
            roles[0] = _role;
            _setRolesPermission(_functionSig, roles);
        } else {
            _updateRolePermission(_functionSig, _role, false);
        }
    }

    function setupPublicPermission(bytes4 _functionSig, bool _enabled) external {
        if (_enabled) {
            _setPublicPermission(_functionSig);
        } else {
            _updatePublicPermission(_functionSig, false);
        }
    }
}

contract PermissionManagerViewTest is Test {
    TestPermissionManagerView internal testPermissionManagerView;

    // Test addresses
    address internal user1 = address(0x1);
    address internal user2 = address(0x2);
    address internal user3 = address(0x3);

    // Role constants
    uint8 internal constant ADMIN_ROLE = 0;
    uint8 internal constant USER_ROLE = 1;
    uint8 internal constant OPERATOR_ROLE = 2;

    // Function signatures for testing
    bytes4 internal constant TEST_FUNCTION_1 = bytes4(keccak256("testFunction1()"));
    bytes4 internal constant TEST_FUNCTION_2 = bytes4(keccak256("testFunction2()"));

    function setUp() public {
        testPermissionManagerView = new TestPermissionManagerView();
    }

    /* ======== TEST getUserRolesInGroup ======== */

    function test_getUserRolesInGroup_ReturnsEmptyForNewUser() public view {
        bytes32 roles = testPermissionManagerView.getUserRolesInGroup(0, user1);
        assertEq(roles, bytes32(0), "New user should have no roles");
    }

    function test_getUserRolesInGroup_ReturnsCorrectRoles() public {
        // Add ADMIN_ROLE to user1 in group 0
        testPermissionManagerView.setupTestData(0, user1, ADMIN_ROLE);

        bytes32 roles = testPermissionManagerView.getUserRolesInGroup(0, user1);
        // ADMIN_ROLE (0) should set bit 0 (whitelist)
        uint256 expectedBitPosition = ADMIN_ROLE * 2;
        assertEq(uint256(roles) & (1 << expectedBitPosition), 1 << expectedBitPosition, "User should have ADMIN_ROLE");
    }

    /* ======== TEST doesUserHaveRole ======== */

    function test_doesUserHaveRole_ReturnsFalseForNewUser() public view {
        uint16[] memory groups = new uint16[](1);
        groups[0] = 0;

        bool hasRole = testPermissionManagerView.doesUserHaveRole(groups, user1, ADMIN_ROLE);
        assertFalse(hasRole, "New user should not have any role");
    }

    function test_doesUserHaveRole_ReturnsTrueWhenWhitelisted() public {
        testPermissionManagerView.setupTestData(0, user1, ADMIN_ROLE);

        uint16[] memory groups = new uint16[](1);
        groups[0] = 0;

        bool hasRole = testPermissionManagerView.doesUserHaveRole(groups, user1, ADMIN_ROLE);
        assertTrue(hasRole, "User should have ADMIN_ROLE");
    }

    function test_doesUserHaveRole_ReturnsFalseWhenBlacklisted() public {
        testPermissionManagerView.setupTestData(0, user1, ADMIN_ROLE);
        testPermissionManagerView.setupBlacklist(0, user1, ADMIN_ROLE);

        uint16[] memory groups = new uint16[](1);
        groups[0] = 0;

        bool hasRole = testPermissionManagerView.doesUserHaveRole(groups, user1, ADMIN_ROLE);
        assertFalse(hasRole, "Blacklisted user should not have role");
    }

    function test_doesUserHaveRole_WorksAcrossMultipleGroups() public {
        // Add role in group 1
        testPermissionManagerView.setupTestData(1, user1, USER_ROLE);

        uint16[] memory groups = new uint16[](2);
        groups[0] = 0;
        groups[1] = 1;

        bool hasRole = testPermissionManagerView.doesUserHaveRole(groups, user1, USER_ROLE);
        assertTrue(hasRole, "User should have role from group 1");
    }

    /* ======== TEST isPublicFunction ======== */

    function test_isPublicFunction_ReturnsFalseByDefault() public view {
        bool isPublic = testPermissionManagerView.isPublicFunction(TEST_FUNCTION_1);
        assertFalse(isPublic, "Function should not be public by default");
    }

    function test_isPublicFunction_ReturnsTrueWhenSet() public {
        testPermissionManagerView.setupPublicPermission(TEST_FUNCTION_1, true);

        bool isPublic = testPermissionManagerView.isPublicFunction(TEST_FUNCTION_1);
        assertTrue(isPublic, "Function should be public");
    }

    /* ======== TEST canCall ======== */

    function test_canCall_ReturnsFalseForUnauthorizedUser() public view {
        bool canCall = testPermissionManagerView.canCall(user1, TEST_FUNCTION_1);
        assertFalse(canCall, "Unauthorized user should not be able to call function");
    }

    function test_canCall_ReturnsTrueForPublicFunction() public {
        testPermissionManagerView.setupPublicPermission(TEST_FUNCTION_1, true);

        bool canCall = testPermissionManagerView.canCall(user1, TEST_FUNCTION_1);
        assertTrue(canCall, "Anyone should be able to call public function");
    }

    function test_canCall_ReturnsTrueForAuthorizedUser() public {
        // Give user1 ADMIN_ROLE in group 0
        testPermissionManagerView.setupTestData(0, user1, ADMIN_ROLE);
        // Give ADMIN_ROLE permission to call TEST_FUNCTION_1
        testPermissionManagerView.setupRolePermission(ADMIN_ROLE, TEST_FUNCTION_1, true);

        bool canCall = testPermissionManagerView.canCall(user1, TEST_FUNCTION_1);
        assertTrue(canCall, "User with proper role should be able to call function");
    }

    function test_canCall_ReturnsFalseForBlacklistedUser() public {
        // Give user1 ADMIN_ROLE in group 0
        testPermissionManagerView.setupTestData(0, user1, ADMIN_ROLE);
        // Give ADMIN_ROLE permission to call TEST_FUNCTION_1
        testPermissionManagerView.setupRolePermission(ADMIN_ROLE, TEST_FUNCTION_1, true);
        // Blacklist user1
        testPermissionManagerView.setupBlacklist(0, user1, ADMIN_ROLE);

        bool canCall = testPermissionManagerView.canCall(user1, TEST_FUNCTION_1);
        assertFalse(canCall, "Blacklisted user should not be able to call function");
    }

    /* ======== TEST Error Cases ======== */

    function test_doesUserHaveRole_RevertsForInvalidRole() public {
        uint16[] memory groups = new uint16[](1);
        groups[0] = 0;

        vm.expectRevert(abi.encodeWithSignature("InvalidRoleId(uint8)", 128));
        testPermissionManagerView.doesUserHaveRole(groups, user1, 128);
    }
}
