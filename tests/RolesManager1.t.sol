// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../contracts/SygFactory.sol";
import "../contracts/RolesManager.sol";
import "./TestHelper.sol";

contract RolesManager1Test is TestHelper {

    function setUp() public {
        _setUpAddressesAndDeploy();
        _initializeFactory();
    }

    /* ======== ROLE CHECK TESTS ======== */

    function test_IsRoleManager_ReturnsTrueForRoleManager() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertTrue(sygFactory.isRoleManager(roleManager, groupIds));
    }

    function test_IsRoleManager_ReturnsFalseForNonRoleManager() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertFalse(sygFactory.isRoleManager(testUser, groupIds));
    }

    function test_IsToken_ReturnsTrueForToken() public {
        // Deploy a token which automatically gets TOKEN role
        uint16[] memory tokenGroupIds = new uint16[](1);
        tokenGroupIds[0] = 1;
        vm.prank(roleManager);
        address token = sygFactory.deployToken("Test Token", "TEST", 18, "https://test.com", tokenGroupIds, 1 days);

        uint16[] memory groupIds = _createDefaultGroupArray();
        assertTrue(sygFactory.isToken(token, groupIds));
    }

    function test_IsToken_ReturnsFalseForNonToken() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertFalse(sygFactory.isToken(testUser, groupIds));
    }

    /* ======== ROLE UPDATE TESTS ======== */

    function test_UpdateRoleManager_GrantsRole() public {
        uint16 groupId = 0; // System role uses default group
        vm.prank(deployer); // PLATFORM_ADMIN
        sygFactory.updateRoleManager(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isRoleManager(testUser, groupIds));
    }

    function test_UpdateRoleManager_RevertsWhenUnauthorized() public {
        vm.prank(unauthorizedUser);
        vm.expectRevert(); // requiresAuth
        sygFactory.updateRoleManager(0, testUser, true);
    }

    function test_UpdateRoleManager_RevokesRole() public {
        uint16 groupId = 0;
        vm.prank(deployer); // PLATFORM_ADMIN
        sygFactory.updateRoleManager(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isRoleManager(testUser, groupIds));

        vm.prank(deployer); // PLATFORM_ADMIN
        sygFactory.updateRoleManager(groupId, testUser, false);
        assertFalse(sygFactory.isRoleManager(testUser, groupIds));
    }

    function test_UpdateOperator_GrantsRole() public {
        uint16 groupId = 0; // System role uses default group
        vm.prank(roleManager);
        sygFactory.updateOperator(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isOperator(testUser, groupIds));
    }

    function test_UpdateOperator_RevertsWhenUnauthorized() public {
        vm.prank(unauthorizedUser);
        vm.expectRevert(); // requiresAuth
        sygFactory.updateOperator(0, testUser, true);
    }

    function test_UpdateOperator_RevokesRole() public {
        uint16 groupId = 0;
        vm.prank(roleManager);
        sygFactory.updateOperator(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isOperator(testUser, groupIds));

        vm.prank(roleManager);
        sygFactory.updateOperator(groupId, testUser, false);
        assertFalse(sygFactory.isOperator(testUser, groupIds));
    }

    function test_UpdateSystem_GrantsRole() public {
        uint16 groupId = 0; // System role uses default group
        vm.prank(roleManager);
        sygFactory.updateSystem(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isSystem(testUser, groupIds));
    }

    function test_UpdateSystem_RevertsWhenUnauthorized() public {
        vm.prank(unauthorizedUser);
        vm.expectRevert(); // requiresAuth
        sygFactory.updateSystem(0, testUser, true);
    }

    function test_UpdateSystem_RevokesRole() public {
        uint16 groupId = 0;
        vm.prank(roleManager);
        sygFactory.updateSystem(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isSystem(testUser, groupIds));

        vm.prank(roleManager);
        sygFactory.updateSystem(groupId, testUser, false);
        assertFalse(sygFactory.isSystem(testUser, groupIds));
    }

    function test_UpdatePauser_GrantsRole() public {
        uint16 groupId = 0; // System role uses default group
        vm.prank(deployer); // PLATFORM_ADMIN
        sygFactory.updatePauser(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isPauser(testUser, groupIds));
    }

    function test_UpdatePauser_RevertsWhenUnauthorized() public {
        vm.prank(unauthorizedUser);
        vm.expectRevert(); // requiresAuth
        sygFactory.updatePauser(0, testUser, true);
    }

    function test_UpdatePauser_RevokesRole() public {
        uint16 groupId = 0;
        vm.prank(deployer); // PLATFORM_ADMIN
        sygFactory.updatePauser(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isPauser(testUser, groupIds));

        vm.prank(deployer); // PLATFORM_ADMIN
        sygFactory.updatePauser(groupId, testUser, false);
        assertFalse(sygFactory.isPauser(testUser, groupIds));
    }

    function test_UpdateMinterBurner_GrantsRole() public {
        uint16 groupId = 1;
        vm.prank(roleManager);
        sygFactory.updateMinterBurner(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isMinterBurner(testUser, groupIds));
    }

    function test_UpdateMinterBurner_RevertsWhenUnauthorized() public {
        vm.prank(unauthorizedUser);
        vm.expectRevert(); // requiresAuth
        sygFactory.updateMinterBurner(1, testUser, true);
    }

    function test_UpdateMinterBurner_RevertsWhenInvalidGroupId() public {
        vm.prank(roleManager);
        vm.expectRevert(RolesManager.InvalidGroupId.selector);
        sygFactory.updateMinterBurner(0, testUser, true);
    }

    function test_UpdateMinterBurner_RevokesRole() public {
        uint16 groupId = 1;
        vm.prank(roleManager);
        sygFactory.updateMinterBurner(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isMinterBurner(testUser, groupIds));

        vm.prank(roleManager);
        sygFactory.updateMinterBurner(groupId, testUser, false);
        assertFalse(sygFactory.isMinterBurner(testUser, groupIds));
    }

    function test_UpdateTokenUserManager_GrantsRole() public {
        uint16 groupId = 1;
        vm.prank(roleManager);
        sygFactory.updateTokenUserManager(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isTokenUserManager(testUser, groupIds));
    }

    function test_UpdateTokenUserManager_RevertsWhenUnauthorized() public {
        vm.prank(unauthorizedUser);
        vm.expectRevert(); // requiresAuth
        sygFactory.updateTokenUserManager(1, testUser, true);
    }

    function test_UpdateTokenUserManager_RevertsWhenInvalidGroupId() public {
        vm.prank(roleManager);
        vm.expectRevert(RolesManager.InvalidGroupId.selector);
        sygFactory.updateTokenUserManager(0, testUser, true);
    }

    function test_UpdateTokenUserManager_RevokesRole() public {
        uint16 groupId = 1;
        vm.prank(roleManager);
        sygFactory.updateTokenUserManager(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isTokenUserManager(testUser, groupIds));

        vm.prank(roleManager);
        sygFactory.updateTokenUserManager(groupId, testUser, false);
        assertFalse(sygFactory.isTokenUserManager(testUser, groupIds));
    }

    function test_UpdateTokenUser_GrantsRole() public {
        uint16 groupId = 1;
        vm.prank(roleManager);
        sygFactory.updateTokenUser(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isTokenUser(testUser, groupIds));
    }

    function test_UpdateTokenUser_RevertsWhenUnauthorized() public {
        vm.prank(unauthorizedUser);
        vm.expectRevert(); // requiresAuth
        sygFactory.updateTokenUser(1, testUser, true);
    }

    function test_UpdateTokenUser_RevertsWhenInvalidGroupId() public {
        vm.prank(roleManager);
        vm.expectRevert(RolesManager.InvalidGroupId.selector);
        sygFactory.updateTokenUser(0, testUser, true);
    }

    function test_UpdateTokenUser_RevokesRole() public {
        uint16 groupId = 1;
        vm.prank(roleManager);
        sygFactory.updateTokenUser(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isTokenUser(testUser, groupIds));

        vm.prank(roleManager);
        sygFactory.updateTokenUser(groupId, testUser, false);
        assertFalse(sygFactory.isTokenUser(testUser, groupIds));
    }

    function test_BlacklistTokenUser_BlacklistsUser() public {
        uint16 groupId = 1;
        // First give the user token user role
        vm.prank(roleManager);
        sygFactory.updateTokenUser(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isTokenUser(testUser, groupIds));

        // Then blacklist them
        vm.prank(roleManager);
        sygFactory.blacklistTokenUser(groupId, testUser, true);

        assertFalse(sygFactory.isTokenUser(testUser, groupIds));
    }

    function test_BlacklistTokenUser_RevertsWhenUnauthorized() public {
        vm.prank(unauthorizedUser);
        vm.expectRevert(); // requiresAuth
        sygFactory.blacklistTokenUser(1, testUser, true);
    }

    function test_BlacklistTokenUser_RevertsWhenInvalidGroupId() public {
        vm.prank(roleManager);
        vm.expectRevert(RolesManager.InvalidGroupId.selector);
        sygFactory.blacklistTokenUser(0, testUser, true);
    }

    function test_BlacklistTokenUser_UnblacklistsUser() public {
        uint16 groupId = 1;
        vm.prank(roleManager);
        sygFactory.updateTokenUser(groupId, testUser, true);

        uint16[] memory groupIds = _createGroupArray(groupId);
        assertTrue(sygFactory.isTokenUser(testUser, groupIds));

        // Blacklist
        vm.prank(roleManager);
        sygFactory.blacklistTokenUser(groupId, testUser, true);
        assertFalse(sygFactory.isTokenUser(testUser, groupIds));

        // Unblacklist
        vm.prank(roleManager);
        sygFactory.blacklistTokenUser(groupId, testUser, false);
        assertFalse(sygFactory.isTokenUser(testUser, groupIds));
    }
}
