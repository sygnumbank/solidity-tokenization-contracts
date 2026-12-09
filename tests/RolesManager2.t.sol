// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../contracts/SygFactory.sol";
import "../contracts/RolesManager.sol";
import "./TestHelper.sol";

contract RolesManager2Test is TestHelper {

    function setUp() public {
        _setUpAddressesAndDeploy();
        _initializeFactory();
    }

    /* ======== TOKEN ROLE TESTS WITH CUSTOM GROUP ID ======== */

    function test_UpdateMinterBurner_AsToken_UsesCustomGroupId() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 5;
        
        address token = _deployToken(
            operatorWallet,
            "TestToken",
            "TT",
            18,
            "uri",
            groupIds
        );

        // Enable custom group ID for the token (automatically assigns next ID = 1)
        vm.prank(roleManager);
        sygFactory.enableCustomGroupId(token);

        // Token calls updateMinterBurner, should use custom group ID (1001 = first custom ID)
        vm.prank(token);
        sygFactory.updateMinterBurner(999, testUser, true);

        // Check that role was granted in custom group ID (1001), not 999
        uint16[] memory customGroupIds = _createGroupArray(1001);
        assertTrue(sygFactory.isMinterBurner(testUser, customGroupIds));
    }

    function test_UpdateMinterBurner_AsToken_NoCustomGroupId_RevertsInvalidGroupId() public {
        // Deploy a token without custom group ID
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 5;

        address token = _deployToken(
            operatorWallet,
            "TestToken",
            "TT",
            18,
            "uri",
            groupIds
        );

        // Token calls updateMinterBurner with groupId 0, should revert because customGroupId is 0
        vm.prank(token);
        vm.expectRevert(RolesManager.InvalidGroupId.selector);
        sygFactory.updateMinterBurner(0, testUser, true);
    }

    function test_UpdateTokenUserManager_AsToken_UsesCustomGroupId() public {
        // Deploy a token with custom group ID
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 5;
        
        address token = _deployToken(
            operatorWallet,
            "TestToken",
            "TT",
            18,
            "uri",
            groupIds
        );

        // Enable custom group ID for the token (automatically assigns next ID)
        vm.prank(roleManager);
        sygFactory.enableCustomGroupId(token);

        // Token calls updateTokenUserManager, should use custom group ID (1001 = first custom ID)
        vm.prank(token);
        sygFactory.updateTokenUserManager(999, testUser, true);

        // Check that role was granted in custom group ID (1001), not 999
        uint16[] memory customGroupIds = _createGroupArray(1001);
        assertTrue(sygFactory.isTokenUserManager(testUser, customGroupIds));
    }

    function test_UpdateTokenUserManager_AsToken_NoCustomGroupId_RevertsInvalidGroupId() public {
        // Deploy a token without custom group ID
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 5;

        address token = _deployToken(
            operatorWallet,
            "TestToken",
            "TT",
            18,
            "uri",
            groupIds
        );

        // Token calls updateTokenUserManager with groupId 0, should revert because customGroupId is 0
        vm.prank(token);
        vm.expectRevert(RolesManager.InvalidGroupId.selector);
        sygFactory.updateTokenUserManager(0, testUser, true);
    }

    function test_UpdateTokenUser_AsToken_UsesCustomGroupId() public {
        // Deploy a token with custom group ID
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 5;

        address token = _deployToken(
            operatorWallet,
            "TestToken",
            "TT",
            18,
            "uri",
            groupIds
        );

        // Enable custom group ID for the token (automatically assigns next ID)
        vm.prank(roleManager);
        sygFactory.enableCustomGroupId(token);

        // Token calls updateTokenUser, should use custom group ID (1001 = first custom ID)
        vm.prank(token);
        sygFactory.updateTokenUser(999, testUser, true);

        // Check that role was granted in custom group ID (1001), not 999
        uint16[] memory customGroupIds = _createGroupArray(1001);
        assertTrue(sygFactory.isTokenUser(testUser, customGroupIds));
    }

    function test_UpdateTokenUser_AsToken_NoCustomGroupId_RevertsInvalidGroupId() public {
        // Deploy a token without custom group ID
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 5;

        address token = _deployToken(
            operatorWallet,
            "TestToken",
            "TT",
            18,
            "uri",
            groupIds
        );

        // Token calls updateTokenUser with groupId 0, should revert because customGroupId is 0
        vm.prank(token);
        vm.expectRevert(RolesManager.InvalidGroupId.selector);
        sygFactory.updateTokenUser(0, testUser, true);
    }

    function test_BlacklistTokenUser_AsToken_UsesCustomGroupId() public {
        // Deploy a token with custom group ID
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 5;
        
        address token = _deployToken(
            operatorWallet,
            "TestToken",
            "TT",
            18,
            "uri",
            groupIds
        );

        // Enable custom group ID for the token (automatically assigns next ID)
        vm.prank(roleManager);
        sygFactory.enableCustomGroupId(token);

        // First add the user to TOKEN_USER role
        vm.prank(token);
        sygFactory.updateTokenUser(999, testUser, true);

        uint16[] memory customGroupIds = _createGroupArray(1001);
        assertTrue(sygFactory.isTokenUser(testUser, customGroupIds));

        // Token calls blacklistTokenUser, should use custom group ID (1001 = first custom ID)
        vm.prank(token);
        sygFactory.blacklistTokenUser(999, testUser, true);

        // Check that user is blacklisted in custom group ID (1001)
        assertFalse(sygFactory.isTokenUser(testUser, customGroupIds));
    }

    function test_BlacklistTokenUser_AsToken_NoCustomGroupId_RevertsInvalidGroupId() public {
        // Deploy a token without custom group ID
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 5;

        address token = _deployToken(
            operatorWallet,
            "TestToken",
            "TT",
            18,
            "uri",
            groupIds
        );

        // Token calls blacklistTokenUser with groupId 0, should revert because customGroupId is 0
        vm.prank(token);
        vm.expectRevert(RolesManager.InvalidGroupId.selector);
        sygFactory.blacklistTokenUser(0, testUser, true);
    }

    /* ======== NEGATIVE ROLE CHECK TESTS ======== */

    function test_IsOperator_ReturnsFalseForNonOperator() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertFalse(sygFactory.isOperator(testUser, groupIds));
    }

    function test_IsSystem_ReturnsFalseForNonSystem() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertFalse(sygFactory.isSystem(testUser, groupIds));
    }

    function test_IsPauser_ReturnsFalseForNonPauser() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertFalse(sygFactory.isPauser(testUser, groupIds));
    }

    function test_IsMinterBurner_ReturnsFalseForNonMinterBurner() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertFalse(sygFactory.isMinterBurner(testUser, groupIds));
    }

    function test_IsTokenUserManager_ReturnsFalseForNonTokenUserManager() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertFalse(sygFactory.isTokenUserManager(testUser, groupIds));
    }

    function test_IsTokenUser_ReturnsFalseForNonTokenUser() public view {
        uint16[] memory groupIds = _createDefaultGroupArray();
        assertFalse(sygFactory.isTokenUser(testUser, groupIds));
    }
}
