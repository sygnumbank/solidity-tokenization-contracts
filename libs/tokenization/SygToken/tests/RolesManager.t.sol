// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {RolesManager} from "../contracts/RolesManager.sol";
import {TestHelper, MockSygFactory} from "./TestHelper.sol";
import {ISygFactory} from "apps/tokenization/SygFactory/interfaces/ISygFactory.sol";

contract TestableRolesManager is RolesManager {
    // Make contract testable by providing a concrete implementation

    function initializePermissions(address _permissionManager) external {
        _permissioned_init(_permissionManager);
    }

}

contract RolesManagerTest is TestHelper {
    TestableRolesManager public rolesManager;
    MockSygFactory public mockFactory;

    function setUp() public {
        mockFactory = new MockSygFactory();
        rolesManager = new TestableRolesManager();
        rolesManager.initializePermissions(address(mockFactory));

        // Setup default token info
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 0);
    }

    /* ======== ROLE CHECKING TESTS ======== */

    function test_IsRoleManager_ReturnsTrueWhenRoleAssigned() public {
        // Setup
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 0);

        vm.prank(address(rolesManager));
        mockFactory.setRoleManager(TEST_USER, 1, true);

        // Test
        bool result = rolesManager.isRoleManager(TEST_USER);
        assertTrue(result);
    }

    function test_IsRoleManager_ReturnsFalseWhenRoleNotAssigned() public view {
        bool result = rolesManager.isRoleManager(TEST_USER);
        assertFalse(result);
    }

    function test_IsOperator_ReturnsTrueWhenRoleAssigned() public {
        vm.prank(address(rolesManager));
        mockFactory.setOperator(TEST_USER, 1, true);

        bool result = rolesManager.isOperator(TEST_USER);
        assertTrue(result);
    }

    function test_IsOperator_ReturnsFalseWhenRoleNotAssigned() public view {
        bool result = rolesManager.isOperator(TEST_USER);
        assertFalse(result);
    }

    function test_IsSystem_ReturnsTrueWhenRoleAssigned() public {
        vm.prank(address(rolesManager));
        mockFactory.setSystem(TEST_USER, 1, true);

        bool result = rolesManager.isSystem(TEST_USER);
        assertTrue(result);
    }

    function test_IsSystem_ReturnsFalseWhenRoleNotAssigned() public view {
        bool result = rolesManager.isSystem(TEST_USER);
        assertFalse(result);
    }

    function test_IsPauser_ReturnsTrueWhenRoleAssigned() public {
        vm.prank(address(rolesManager));
        mockFactory.setPauser(TEST_USER, 1, true);

        bool result = rolesManager.isPauser(TEST_USER);
        assertTrue(result);
    }

    function test_IsPauser_ReturnsFalseWhenRoleNotAssigned() public view {
        bool result = rolesManager.isPauser(TEST_USER);
        assertFalse(result);
    }

    function test_IsMinterBurner_ReturnsTrueWhenRoleAssigned() public {
        vm.prank(address(rolesManager));
        mockFactory.setMinterBurner(TEST_USER, 1, true);

        bool result = rolesManager.isMinterBurner(TEST_USER);
        assertTrue(result);
    }

    function test_IsMinterBurner_ReturnsFalseWhenRoleNotAssigned() public view {
        bool result = rolesManager.isMinterBurner(TEST_USER);
        assertFalse(result);
    }

    function test_IsTokenUserManager_ReturnsTrueWhenRoleAssigned() public {
        vm.prank(address(rolesManager));
        mockFactory.setTokenUserManager(TEST_USER, 1, true);

        bool result = rolesManager.isTokenUserManager(TEST_USER);
        assertTrue(result);
    }

    function test_IsTokenUserManager_ReturnsFalseWhenRoleNotAssigned() public view {
        bool result = rolesManager.isTokenUserManager(TEST_USER);
        assertFalse(result);
    }

    function test_IsTokenUser_ReturnsTrueWhenRoleAssigned() public {
        vm.prank(address(rolesManager));
        mockFactory.setTokenUser(TEST_USER, 1, true);

        bool result = rolesManager.isTokenUser(TEST_USER);
        assertTrue(result);
    }

    function test_IsTokenUser_ReturnsFalseWhenRoleNotAssigned() public view {
        bool result = rolesManager.isTokenUser(TEST_USER);
        assertFalse(result);
    }

    /* ======== USER MANAGEMENT TESTS ======== */

    function test_UpdateMinterBurner_RevertsWhenCustomGroupIdNotEnabled() public {
        // Setup: customGroupId = 0
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 0);

        // Test: Should revert with InvalidGroupId from factory
        vm.expectRevert("InvalidGroupId");
        rolesManager.updateMinterBurner(TEST_USER, true);
    }

    function test_UpdateMinterBurner_SucceedsWhenCustomGroupIdEnabled() public {
        // Setup: customGroupId = 1001
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 1001);

        // Test: Should succeed and emit event
        vm.expectEmit(true, true, false, true);
        emit RolesManager.MinterBurnerUpdated(TEST_USER, true);
        rolesManager.updateMinterBurner(TEST_USER, true);
    }

    function test_UpdateMinterBurner_CanRevokeRole() public {
        // Setup: customGroupId = 1001
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 1001);

        // Test: Should succeed and emit event for revoke
        vm.expectEmit(true, true, false, true);
        emit RolesManager.MinterBurnerUpdated(TEST_USER, false);
        rolesManager.updateMinterBurner(TEST_USER, false);
    }

    function test_UpdateTokenUserManager_RevertsWhenCustomGroupIdNotEnabled() public {
        // Setup: customGroupId = 0
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 0);

        // Test: Should revert with InvalidGroupId from factory
        vm.expectRevert("InvalidGroupId");
        rolesManager.updateTokenUserManager(TEST_USER, true);
    }

    function test_UpdateTokenUserManager_SucceedsWhenCustomGroupIdEnabled() public {
        // Setup: customGroupId = 1001
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 1001);

        // Test: Should succeed and emit event
        vm.expectEmit(true, true, false, true);
        emit RolesManager.TokenUserManagerUpdated(TEST_USER, true);
        rolesManager.updateTokenUserManager(TEST_USER, true);
    }

    function test_UpdateTokenUserManager_CanRevokeRole() public {
        // Setup: customGroupId = 1001
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 1001);

        // Test: Should succeed and emit event for revoke
        vm.expectEmit(true, true, false, true);
        emit RolesManager.TokenUserManagerUpdated(TEST_USER, false);
        rolesManager.updateTokenUserManager(TEST_USER, false);
    }

    function test_UpdateTokenUser_RevertsWhenCustomGroupIdNotEnabled() public {
        // Setup: customGroupId = 0
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 0);

        // Test: Should revert with InvalidGroupId from factory
        vm.expectRevert("InvalidGroupId");
        rolesManager.updateTokenUser(TEST_USER, true);
    }

    function test_UpdateTokenUser_SucceedsWhenCustomGroupIdEnabled() public {
        // Setup: customGroupId = 1001
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 1001);

        // Test: Should succeed and emit event
        vm.expectEmit(true, true, false, true);
        emit RolesManager.TokenUserUpdated(TEST_USER, true);
        rolesManager.updateTokenUser(TEST_USER, true);

        // Verify the call was made
        assertTrue(mockFactory.updateTokenUserCalls(1001, TEST_USER));
    }

    function test_UpdateTokenUser_CanRevokeRole() public {
        // Setup: customGroupId = 1001
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 1001);

        // Test: Should succeed and emit event for revoke
        vm.expectEmit(true, true, false, true);
        emit RolesManager.TokenUserUpdated(TEST_USER, false);
        rolesManager.updateTokenUser(TEST_USER, false);

        // Verify the call was made
        assertFalse(mockFactory.updateTokenUserCalls(1001, TEST_USER));
    }

    function test_BlacklistTokenUser_RevertsWhenCustomGroupIdNotEnabled() public {
        // Setup: customGroupId = 0
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 0);

        // Test: Should revert with InvalidGroupId from factory
        vm.expectRevert("InvalidGroupId");
        rolesManager.blacklistTokenUser(TEST_USER, true);
    }

    function test_BlacklistTokenUser_SucceedsWhenCustomGroupIdEnabled() public {
        // Setup: customGroupId = 1001
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 1001);

        // Test: Should succeed and emit event
        vm.expectEmit(true, true, false, true);
        emit RolesManager.TokenUserBlacklisted(TEST_USER, true);
        rolesManager.blacklistTokenUser(TEST_USER, true);

        // Verify the call was made
        assertTrue(mockFactory.blacklistTokenUserCalls(1001, TEST_USER));
    }

    function test_BlacklistTokenUser_CanUnblacklist() public {
        // Setup: customGroupId = 1001
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 1001);

        // Test: Should succeed and emit event for unblacklist
        vm.expectEmit(true, true, false, true);
        emit RolesManager.TokenUserBlacklisted(TEST_USER, false);
        rolesManager.blacklistTokenUser(TEST_USER, false);

        // Verify the call was made
        assertFalse(mockFactory.blacklistTokenUserCalls(1001, TEST_USER));
    }

    /* ======== _loadApplicablePermissionGroups TESTS ======== */

    function test_LoadApplicablePermissionGroups_WithoutCustomGroup() public {
        // Setup: customGroupId = 0
        uint16[] memory groupIds = new uint16[](2);
        groupIds[0] = 1;
        groupIds[1] = 2;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 0);

        // Test: Should return only groupIds (test indirectly through role checking)
        vm.prank(address(rolesManager));
        mockFactory.setRoleManager(TEST_USER, 1, true);

        assertTrue(rolesManager.isRoleManager(TEST_USER));
    }

    function test_LoadApplicablePermissionGroups_WithCustomGroup() public {
        // Setup: customGroupId = 1001
        uint16[] memory groupIds = new uint16[](2);
        groupIds[0] = 1;
        groupIds[1] = 2;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 1001);

        // Test: Should return groupIds + customGroupId
        // Verify role checking works with custom group
        vm.prank(address(rolesManager));
        mockFactory.setRoleManager(TEST_USER, 1001, true);

        assertTrue(rolesManager.isRoleManager(TEST_USER));
    }

    function test_LoadApplicablePermissionGroups_ChecksAllGroups() public {
        // Setup: Multiple groups
        uint16[] memory groupIds = new uint16[](2);
        groupIds[0] = 1;
        groupIds[1] = 2;
        mockFactory.setTokenInfo(address(rolesManager), groupIds, 0);

        // Set role only in second group
        vm.prank(address(rolesManager));
        mockFactory.setRoleManager(TEST_USER, 2, true);

        // Should find role in second group
        assertTrue(rolesManager.isRoleManager(TEST_USER));
    }
}
