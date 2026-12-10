// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../contracts/SygFactory.sol";
import "../contracts/RolesManager.sol";
import "./TestHelper.sol";

/**
 * @title RolesManager3Test
 * @notice Tests for missing coverage in RolesManager (100% coverage target)
 */
contract RolesManager3Test is TestHelper {
    address public pauserWallet;
    address public systemWallet;

    function setUp() public {
        _setUpAddressesAndDeploy();
        _initializeFactory();

        pauserWallet = makeAddr("pauser");
        systemWallet = makeAddr("system");
    }

    /* ======== PLATFORM ADMIN TESTS ======== */

    function test_IsPlatformAdmin_ReturnsTrueForPlatformAdmin() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertTrue(sygFactory.isPlatformAdmin(deployer, groupIds));
    }

    function test_IsPlatformAdmin_ReturnsFalseForNonPlatformAdmin() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertFalse(sygFactory.isPlatformAdmin(testUser, groupIds));
    }

    function test_UpdatePlatformAdmin_GrantsRole() public {
        uint16 groupId = 0;
        vm.prank(deployer); // PLATFORM_ADMIN
        sygFactory.updatePlatformAdmin(groupId, testUser, true);

        uint16[] memory groupIds = _createDefaultGroupArray();
        assertTrue(sygFactory.isPlatformAdmin(testUser, groupIds));
    }

    function test_UpdatePlatformAdmin_RevokesRole() public {
        uint16 groupId = 0;
        // First grant the role
        vm.prank(deployer); // PLATFORM_ADMIN
        sygFactory.updatePlatformAdmin(groupId, testUser, true);

        uint16[] memory groupIds = _createDefaultGroupArray();
        assertTrue(sygFactory.isPlatformAdmin(testUser, groupIds));

        // Then revoke it
        vm.prank(deployer);
        sygFactory.updatePlatformAdmin(groupId, testUser, false);
        assertFalse(sygFactory.isPlatformAdmin(testUser, groupIds));
    }

    function test_UpdatePlatformAdmin_RevertsWhenUnauthorized() public {
        uint16 groupId = 0;
        vm.prank(unauthorizedUser);
        vm.expectRevert();
        sygFactory.updatePlatformAdmin(groupId, testUser, true);
    }

    /* ======== EMPTY GROUP IDS ARRAY TESTS ======== */

    function test_IsPlatformAdmin_WithEmptyGroupIds_LoadsApplicableGroups() public view {
        uint16[] memory emptyGroupIds = new uint16[](0);
        // deployer has PLATFORM_ADMIN in default group (0)
        assertTrue(sygFactory.isPlatformAdmin(deployer, emptyGroupIds));
    }

    function test_IsRoleManager_WithEmptyGroupIds_LoadsApplicableGroups() public view {
        uint16[] memory emptyGroupIds = new uint16[](0);
        // roleManager has ROLE_MANAGER in default group (0)
        assertTrue(sygFactory.isRoleManager(roleManager, emptyGroupIds));
    }

    function test_IsOperator_WithEmptyGroupIds_LoadsApplicableGroups() public view {
        uint16[] memory emptyGroupIds = new uint16[](0);
        // operatorWallet has OPERATOR in default group (0)
        assertTrue(sygFactory.isOperator(operatorWallet, emptyGroupIds));
    }

    function test_IsSystem_WithEmptyGroupIds_LoadsApplicableGroups() public {
        // First grant system role
        vm.prank(roleManager);
        sygFactory.updateSystem(0, systemWallet, true);

        uint16[] memory emptyGroupIds = new uint16[](0);
        assertTrue(sygFactory.isSystem(systemWallet, emptyGroupIds));
    }

    function test_IsPauser_WithEmptyGroupIds_LoadsApplicableGroups() public {
        // First grant pauser role
        vm.prank(deployer);
        sygFactory.updatePauser(0, pauserWallet, true);

        uint16[] memory emptyGroupIds = new uint16[](0);
        assertTrue(sygFactory.isPauser(pauserWallet, emptyGroupIds));
    }

    function test_IsMinterBurner_WithEmptyGroupIds_LoadsApplicableGroups() public {
        // First grant minter/burner role
        vm.prank(roleManager);
        sygFactory.updateMinterBurner(1, testUser, true);

        uint16[] memory emptyGroupIds = new uint16[](0);
        assertFalse(sygFactory.isMinterBurner(testUser, emptyGroupIds)); // Should be false since testUser is in group 1, not default
    }

    function test_IsTokenUserManager_WithEmptyGroupIds_LoadsApplicableGroups() public {
        // First grant token user manager role
        vm.prank(roleManager);
        sygFactory.updateTokenUserManager(1, testUser, true);

        uint16[] memory emptyGroupIds = new uint16[](0);
        assertFalse(sygFactory.isTokenUserManager(testUser, emptyGroupIds)); // Should be false since testUser is in group 1, not default
    }

    function test_IsToken_WithEmptyGroupIds_LoadsApplicableGroups() public {
        // Deploy a token
        uint16[] memory tokenGroupIds = new uint16[](1);
        tokenGroupIds[0] = 1;
        vm.prank(operatorWallet);
        address token = sygFactory.deployToken("Test", "TEST", 18, "uri", tokenGroupIds, 1 days);

        uint16[] memory emptyGroupIds = new uint16[](0);
        // Token has TOKEN role in default group
        assertTrue(sygFactory.isToken(token, emptyGroupIds));
    }

    function test_IsTokenUser_WithEmptyGroupIds_LoadsApplicableGroups() public {
        // First grant token user role
        vm.prank(operatorWallet);
        sygFactory.updateTokenUser(1, testUser, true);

        uint16[] memory emptyGroupIds = new uint16[](0);
        assertFalse(sygFactory.isTokenUser(testUser, emptyGroupIds)); // Should be false since testUser is in group 1, not default
    }

    /* ======== ADDITIONAL COVERAGE TESTS ======== */

    function test_DoesUserHaveRole_DirectCall() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        // Test direct call to doesUserHaveRole
        // Role values: PLATFORM_ADMIN = 3, ROLE_MANAGER = 4, OPERATOR = 1
        assertTrue(sygFactory.doesUserHaveRole(groupIds, deployer, 3)); // PLATFORM_ADMIN
        assertTrue(sygFactory.doesUserHaveRole(groupIds, roleManager, 4)); // ROLE_MANAGER
        assertTrue(sygFactory.doesUserHaveRole(groupIds, operatorWallet, 1)); // OPERATOR
    }

    function test_CanCall_ChecksPermissions() public view {
        // deployer (PLATFORM_ADMIN) can call updatePlatformAdmin
        assertTrue(sygFactory.canCall(deployer, sygFactory.updatePlatformAdmin.selector));
        // roleManager (ROLE_MANAGER) can call updateOperator
        assertTrue(sygFactory.canCall(roleManager, sygFactory.updateOperator.selector));
        // unauthorizedUser cannot call restricted functions
        assertFalse(sygFactory.canCall(unauthorizedUser, sygFactory.updateOperator.selector));
    }

    function test_IsPublicFunction_ReturnsCorrectly() public view {
        // executeUpgrade is public
        assertTrue(sygFactory.isPublicFunction(sygFactory.executeUpgrade.selector));
        // updatePlatformAdmin is not public
        assertFalse(sygFactory.isPublicFunction(sygFactory.updatePlatformAdmin.selector));
    }

    function test_GetUserRolesInGroup_ReturnsRoleBitmap() public view {
        // Get role bitmap for deployer in default group
        bytes32 roleBitmap = sygFactory.getUserRolesInGroup(0, deployer);
        // deployer has PLATFORM_ADMIN role, so bit 0 should be set
        assertTrue(roleBitmap != bytes32(0));
    }
}
