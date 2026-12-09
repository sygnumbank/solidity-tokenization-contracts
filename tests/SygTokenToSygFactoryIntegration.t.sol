// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../contracts/SygFactory.sol";
import "./TestHelper.sol";
import {SygToken} from "apps/tokenization/SygToken/contracts/SygToken.sol";
import {ISygToken} from "apps/tokenization/SygToken/interfaces/ISygToken.sol";

/**
 * @title SygTokenToSygFactoryIntegrationTest
 * @notice Integration tests that verify the complete flow from SygToken to SygFactory
 */
contract SygTokenToSygFactoryIntegrationTest is TestHelper {
    SygToken public sygTokenImplementation;
    SygToken public sygToken;
    address public tokenHolder;

    function setUp() public {
        _setUpAddressesAndDeploy();
        _initializeFactory();

        // Deploy real SygToken implementation
        sygTokenImplementation = new SygToken();

        // Update the factory to use the real SygToken implementation
        vm.prank(deployer);
        sygFactory.updateSygTokenImplementation(address(sygTokenImplementation));

        tokenHolder = makeAddr("tokenHolder");

        // Deploy a real SygToken using the factory
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 5;

        vm.prank(operatorWallet);
        address tokenAddress = sygFactory.deployToken(
            "TestToken",
            "TT",
            18,
            "https://token.uri",
            groupIds,
            1 days
        );

        sygToken = SygToken(payable(tokenAddress));

        // Enable custom group ID for the token (required for token-specific role management)
        vm.prank(roleManager);
        sygFactory.enableCustomGroupId(address(sygToken));

        // Grant necessary roles to roleManager and operatorWallet in the token's groups
        // so they can call functions on the token
        // roleManager (already has ROLE_MANAGER in group 0) - also add to token groups
        vm.prank(deployer);
        sygFactory.updateRoleManager(5, roleManager, true); // ROLE_MANAGER in group 5

        // operatorWallet (already has OPERATOR in group 0) - also add to token groups
        vm.prank(roleManager);
        sygFactory.updateOperator(5, operatorWallet, true); // OPERATOR in group 5
    }

    /* ======== CORE INTEGRATION TESTS ======== */

    /**
     * @notice Tests the complete flow: SygToken.updateTokenUser -> SygFactory.updateTokenUser
     */
    function test_SygToken_UpdateTokenUser_DelegatesToFactory_WithRoleTokenPermission() public {
        // Act: Call updateTokenUser on SygToken (not Factory)
        // SygToken will delegate this to Factory
        // Note: OPERATOR role can call ISygToken.updateTokenUser (see SygFactory.initialize)
        vm.prank(operatorWallet);
        sygToken.updateTokenUser(testUser, true);

        // Assert: Verify the role was granted in the token's custom group (1001)
        uint16[] memory customGroupIds = _createGroupArray(1001);
        assertTrue(
            sygFactory.isTokenUser(testUser, customGroupIds),
            "User should have TOKEN_USER role in token's custom group"
        );
    }

    /**
     * @notice Tests the complete flow: SygToken.blacklistTokenUser -> SygFactory.blacklistTokenUser
     */
    function test_SygToken_BlacklistTokenUser_DelegatesToFactory_WithRoleTokenPermission() public {
        // Arrange: First add the user to TOKEN_USER role
        // Note: OPERATOR role can call ISygToken.updateTokenUser
        vm.prank(operatorWallet);
        sygToken.updateTokenUser(testUser, true);

        uint16[] memory customGroupIds = _createGroupArray(1001);
        assertTrue(sygFactory.isTokenUser(testUser, customGroupIds), "User should have TOKEN_USER role");

        // Act: Call blacklistTokenUser on SygToken
        // Note: OPERATOR role can call ISygToken.blacklistTokenUser
        vm.prank(operatorWallet);
        sygToken.blacklistTokenUser(testUser, true);

        // Assert: Verify the user is blacklisted
        assertFalse(
            sygFactory.isTokenUser(testUser, customGroupIds),
            "User should be blacklisted from TOKEN_USER role"
        );
    }

    /**
     * @notice Tests the complete flow: SygToken.updateMinterBurner -> SygFactory.updateMinterBurner
     */
    function test_SygToken_UpdateMinterBurner_DelegatesToFactory_WithRoleTokenPermission() public {
        // Act: Call updateMinterBurner on SygToken (not Factory)
        // SygToken will delegate this to Factory via:
        //   ISygFactory(getPermissionManagerAddress()).updateMinterBurner(0, _account, _minterBurner)
        vm.prank(roleManager);
        sygToken.updateMinterBurner(testUser, true);

        // Assert: Verify the role was granted in the token's custom group (1001)
        uint16[] memory customGroupIds = _createGroupArray(1001);
        assertTrue(
            sygFactory.isMinterBurner(testUser, customGroupIds),
            "User should have MINTER_BURNER role in token's custom group"
        );
    }

    /**
     * @notice Tests the complete flow: SygToken.updateTokenUserManager -> SygFactory.updateTokenUserManager
     */
    function test_SygToken_UpdateTokenUserManager_DelegatesToFactory_WithRoleTokenPermission() public {
        // Act: Call updateTokenUserManager on SygToken (not Factory)
        // SygToken will delegate this to Factory via:
        //   ISygFactory(getPermissionManagerAddress()).updateTokenUserManager(0, _account, _roleManager)
        vm.prank(roleManager);
        sygToken.updateTokenUserManager(testUser, true);

        // Assert: Verify the role was granted in the token's custom group (1001)
        uint16[] memory customGroupIds = _createGroupArray(1001);
        assertTrue(
            sygFactory.isTokenUserManager(testUser, customGroupIds),
            "User should have TOKEN_USER_MANAGER role in token's custom group"
        );
    }

    /* ======== COMPREHENSIVE INTEGRATION TEST ======== */

    /**
     * @notice Tests all four SygToken->SygFactory delegation functions in one flow
     * @dev This comprehensive test ensures all Role.TOKEN permissions work together correctly
     *      This test will FAIL if ANY of the four Role.TOKEN permission lines are commented out
     */
    function test_SygToken_AllFourFunctions_WorkWithRoleTokenPermissions() public {
        uint16[] memory customGroupIds = _createGroupArray(1001);

        // 1. updateTokenUser (OPERATOR can call this)
        vm.prank(operatorWallet);
        sygToken.updateTokenUser(testUser, true);
        assertTrue(
            sygFactory.isTokenUser(testUser, customGroupIds),
            "Step 1: updateTokenUser should work"
        );

        // 2. updateMinterBurner (ROLE_MANAGER can call this)
        vm.prank(roleManager);
        sygToken.updateMinterBurner(testUser, true);
        assertTrue(
            sygFactory.isMinterBurner(testUser, customGroupIds),
            "Step 2: updateMinterBurner should work"
        );

        // 3. updateTokenUserManager (ROLE_MANAGER can call this)
        vm.prank(roleManager);
        sygToken.updateTokenUserManager(testUser, true);
        assertTrue(
            sygFactory.isTokenUserManager(testUser, customGroupIds),
            "Step 3: updateTokenUserManager should work"
        );

        // 4. blacklistTokenUser (OPERATOR can call this)
        vm.prank(operatorWallet);
        sygToken.blacklistTokenUser(testUser, true);
        assertFalse(
            sygFactory.isTokenUser(testUser, customGroupIds),
            "Step 4: blacklistTokenUser should work"
        );

        // Verify other roles are still intact after blacklist
        assertTrue(
            sygFactory.isMinterBurner(testUser, customGroupIds),
            "MINTER_BURNER should remain after TOKEN_USER blacklist"
        );
        assertTrue(
            sygFactory.isTokenUserManager(testUser, customGroupIds),
            "TOKEN_USER_MANAGER should remain after TOKEN_USER blacklist"
        );
    }

    /* ======== NEGATIVE TESTS - VERIFY AUTHORIZATION IS STILL REQUIRED ======== */

    /**
     * @notice Verifies that SygToken functions still require proper authorization
     * @dev Even though SygToken has Role.TOKEN at the factory level, the SygToken functions
     *      themselves should still have requiresAuth modifiers that check the caller
     */
    function test_SygToken_UpdateMinterBurner_RevertsWhenCallerUnauthorized() public {
        // Arrange: unauthorizedUser has no permissions

        // Act & Assert: Calling SygToken.updateMinterBurner without authorization should revert
        vm.prank(unauthorizedUser);
        vm.expectRevert();
        sygToken.updateMinterBurner(testUser, true);
    }

    /**
     * @notice Verifies that SygToken functions still require proper authorization
     */
    function test_SygToken_UpdateTokenUserManager_RevertsWhenCallerUnauthorized() public {
        // Act & Assert: Calling SygToken.updateTokenUserManager without authorization should revert
        vm.prank(unauthorizedUser);
        vm.expectRevert();
        sygToken.updateTokenUserManager(testUser, true);
    }

    /**
     * @notice Verifies that SygToken functions still require proper authorization
     */
    function test_SygToken_UpdateTokenUser_RevertsWhenCallerUnauthorized() public {
        // Act & Assert: Calling SygToken.updateTokenUser without authorization should revert
        vm.prank(unauthorizedUser);
        vm.expectRevert();
        sygToken.updateTokenUser(testUser, true);
    }

    /**
     * @notice Verifies that SygToken functions still require proper authorization
     */
    function test_SygToken_BlacklistTokenUser_RevertsWhenCallerUnauthorized() public {
        // Act & Assert: Calling SygToken.blacklistTokenUser without authorization should revert
        vm.prank(unauthorizedUser);
        vm.expectRevert();
        sygToken.blacklistTokenUser(testUser, true);
    }
}
