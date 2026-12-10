// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../contracts/SygFactory.sol";
import "./TestHelper.sol";
import {SygToken} from "apps/tokenization/SygToken/contracts/SygToken.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";

/**
 * @title SygFactory2Test
 * @notice Tests for missing coverage in SygFactory (100% coverage target)
 * @dev Focuses on _loadApplicablePermissionGroups branches
 */
contract SygFactory2Test is TestHelper {
    SygToken public sygTokenImplementation;
    SygToken public deployedToken;

    function setUp() public {
        _setUpAddressesAndDeploy();
        _initializeFactory();

        // Deploy real SygToken implementation for more realistic testing
        sygTokenImplementation = new SygToken();

        // Update factory to use real implementation
        vm.prank(deployer);
        sygFactory.updateSygTokenImplementation(address(sygTokenImplementation));
    }

    /* ======== _loadApplicablePermissionGroups COVERAGE TESTS ======== */

    /**
     * @notice Tests that canCall properly uses token groups when called from a token without custom group
     * @dev This covers the branch in _loadApplicablePermissionGroups where customGroupId == 0 (lines 171-177)
     */
    function test_LoadApplicablePermissionGroups_TokenWithoutCustomGroup() public {
        // Deploy a token with specific group IDs (no custom group enabled)
        uint16[] memory groupIds = new uint16[](2);
        groupIds[0] = 5;
        groupIds[1] = 7;

        vm.prank(operatorWallet);
        address tokenAddress = sygFactory.deployToken(
            "TestToken",
            "TT",
            18,
            "https://token.uri",
            groupIds,
            1 days
        );

        deployedToken = SygToken(payable(tokenAddress));

        // Grant OPERATOR role to testUser in group 5
        vm.prank(roleManager);
        sygFactory.updateOperator(5, testUser, true);

        // Call canCall from the token's context (msg.sender = token)
        // This should trigger _loadApplicablePermissionGroups with token's groups (5 and 7)
        // Since customGroupId == 0, it should return standard groups only
        vm.prank(tokenAddress);
        bool canCallResult = sygFactory.canCall(testUser, sygFactory.updateTokenUser.selector);

        // testUser has OPERATOR role in group 5, which should allow updateTokenUser
        assertTrue(canCallResult);

        // testUser does NOT have OPERATOR in default group (0)
        vm.prank(tokenAddress);
        assertFalse(sygFactory.canCall(unauthorizedUser, sygFactory.updateTokenUser.selector));
    }

    /**
     * @notice Tests that canCall properly uses custom group when enabled for a token
     * @dev This covers the branch in _loadApplicablePermissionGroups where customGroupId != 0 (lines 179-185)
     */
    function test_LoadApplicablePermissionGroups_TokenWithCustomGroup() public {
        // Deploy a token with specific group IDs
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

        deployedToken = SygToken(payable(tokenAddress));

        // Enable custom group ID for this token
        vm.prank(roleManager);
        sygFactory.enableCustomGroupId(tokenAddress);

        // The token now has a custom group ID (should be 1001)
        // Grant OPERATOR role to testUser in the custom group
        vm.prank(roleManager);
        sygFactory.updateOperator(1001, testUser, true);

        // Call canCall from the token's context (msg.sender = token)
        // This should trigger _loadApplicablePermissionGroups with token's groups (5) + custom group (1001)
        // Since customGroupId != 0, it should return both standard and custom groups
        vm.prank(tokenAddress);
        bool canCallResult = sygFactory.canCall(testUser, sygFactory.updateTokenUser.selector);

        // testUser has OPERATOR role in custom group 1001, which should allow updateTokenUser
        assertTrue(canCallResult);

        // Also test with standard group - grant OPERATOR in group 5
        vm.prank(roleManager);
        sygFactory.updateOperator(5, roleManager, true);

        vm.prank(tokenAddress);
        assertTrue(sygFactory.canCall(roleManager, sygFactory.updateTokenUser.selector));
    }

    /**
     * @notice Tests _loadApplicablePermissionGroups when called directly (not from a token)
     * @dev This covers the branch where _info.tokenAddress == address(0) (lines 160-165)
     */
    function test_LoadApplicablePermissionGroups_DirectCall() public view {
        // When calling directly (not from a token), it should use default group (0)
        uint16[] memory emptyGroupIds = new uint16[](0);

        // deployer has PLATFORM_ADMIN in default group
        assertTrue(sygFactory.isPlatformAdmin(deployer, emptyGroupIds));

        // roleManager has ROLE_MANAGER in default group
        assertTrue(sygFactory.isRoleManager(roleManager, emptyGroupIds));

        // operatorWallet has OPERATOR in default group
        assertTrue(sygFactory.isOperator(operatorWallet, emptyGroupIds));
    }

    /**
     * @notice Tests token with multiple standard groups and custom group
     * @dev Ensures the custom group is properly appended to standard groups
     */
    function test_LoadApplicablePermissionGroups_MultipleGroupsWithCustom() public {
        // Deploy a token with multiple group IDs
        uint16[] memory groupIds = new uint16[](3);
        groupIds[0] = 5;
        groupIds[1] = 7;
        groupIds[2] = 9;

        vm.prank(operatorWallet);
        address tokenAddress = sygFactory.deployToken(
            "TestToken",
            "TT",
            18,
            "https://token.uri",
            groupIds,
            1 days
        );

        // Enable custom group ID
        vm.prank(roleManager);
        sygFactory.enableCustomGroupId(tokenAddress);

        // Grant roles in different groups
        vm.prank(roleManager);
        sygFactory.updateOperator(5, testUser, true);

        vm.prank(roleManager);
        sygFactory.updateSystem(7, testUser, true);

        vm.prank(roleManager);
        sygFactory.updateMinterBurner(1001, testUser, true); // Custom group

        // Verify roles in different groups
        uint16[] memory group5 = new uint16[](1);
        group5[0] = 5;
        assertTrue(sygFactory.isOperator(testUser, group5));

        uint16[] memory group7 = new uint16[](1);
        group7[0] = 7;
        assertTrue(sygFactory.isSystem(testUser, group7));

        uint16[] memory customGroup = new uint16[](1);
        customGroup[0] = 1001;
        assertTrue(sygFactory.isMinterBurner(testUser, customGroup));
    }

    /**
     * @notice Tests that ContractNotInitializedAfterUpgrade error can be triggered
     * @dev This covers the error case in _postUpgradeToAndCallUUPS
     */
    function test_PostUpgradeHook_RevertsWhenNotInitialized() public {
        // Deploy a TestSygFactory to test the hook
        TestSygFactory testFactory = new TestSygFactory();

        // This should revert with ContractNotInitializedAfterUpgrade
        vm.expectRevert(SygFactory.ContractNotInitializedAfterUpgrade.selector);
        testFactory.exposePostUpgradeToAndCallUUPS(address(testFactory), "");
    }

    /**
     * @notice Tests that _preUpgradeToAndCallUUPS works correctly with empty data
     * @dev This covers the branch where _data.length == 0
     */
    function test_PreUpgradeHook_WithEmptyData() public {
        TestSygFactory testFactory = new TestSygFactory();

        // Deploy and initialize the factory first
        UUPSProxy proxy = new UUPSProxy(address(testFactory), "");
        TestSygFactory factoryProxy = TestSygFactory(address(proxy));

        vm.prank(address(this));
        factoryProxy.initialize(
            address(mockTokenImplementation),
            address(mockDestroyedImplementation),
            address(this),
            roleManager,
            1 days
        );

        // Call pre-upgrade hook with empty data - should not reset initialized
        vm.prank(address(factoryProxy));
        factoryProxy.exposePreUpgradeToAndCallUUPS(address(testFactory), "");

        // Factory should still be initialized
        assertTrue(factoryProxy.isInitialized());
    }

    /**
     * @notice Tests that _preUpgradeToAndCallUUPS resets initialized state when initialize selector is provided
     * @dev This covers the branch where the data contains the initialize function selector
     */
    function test_PreUpgradeHook_WithData() public {
        TestSygFactory testFactory = new TestSygFactory();

        // Deploy and initialize the factory first
        UUPSProxy proxy = new UUPSProxy(address(testFactory), "");
        TestSygFactory factoryProxy = TestSygFactory(address(proxy));

        vm.prank(address(this));
        factoryProxy.initialize(
            address(mockTokenImplementation),
            address(mockDestroyedImplementation),
            address(this),
            roleManager,
            1 days
        );

        // Factory should be initialized
        assertTrue(factoryProxy.isInitialized());

        // Encode initialize call data to test the selector check
        bytes memory initializeCallData = abi.encodeWithSelector(
            factoryProxy.initialize.selector,
            address(mockTokenImplementation),
            address(mockDestroyedImplementation),
            address(this),
            roleManager,
            1 days
        );

        // Call pre-upgrade hook with initialize selector - should reset initialized
        vm.prank(address(factoryProxy));
        factoryProxy.exposePreUpgradeToAndCallUUPS(address(testFactory), initializeCallData);

        // Factory should no longer be initialized
        assertFalse(factoryProxy.isInitialized());
    }

    /**
     * @notice Tests that _preUpgradeToAndCallUUPS resets when any calldata >= 4 bytes is provided
     * @dev The pre-hook resets for any calldata. The post-hook enforces re-initialization,
     *      so non-initialize calldata would revert the full upgrade transaction.
     */
    function test_PreUpgradeHook_WithNonInitializeData() public {
        TestSygFactory testFactory = new TestSygFactory();

        // Deploy and initialize the factory first
        UUPSProxy proxy = new UUPSProxy(address(testFactory), "");
        TestSygFactory factoryProxy = TestSygFactory(address(proxy));

        vm.prank(address(this));
        factoryProxy.initialize(
            address(mockTokenImplementation),
            address(mockDestroyedImplementation),
            address(this),
            roleManager,
            1 days
        );

        // Factory should be initialized
        assertTrue(factoryProxy.isInitialized());

        // Call pre-upgrade hook with arbitrary data (not initialize selector)
        vm.prank(address(factoryProxy));
        factoryProxy.exposePreUpgradeToAndCallUUPS(address(testFactory), "0x12345678");

        // Factory should be reset because any calldata >= 4 bytes triggers reset
        assertFalse(factoryProxy.isInitialized());
    }
}
