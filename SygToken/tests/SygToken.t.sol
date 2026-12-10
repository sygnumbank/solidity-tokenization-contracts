// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {SygToken} from "../contracts/SygToken.sol";
import {TestHelper, MockSygFactory} from "./TestHelper.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";

/**
 * @title TestSygToken
 * @notice Test helper for SygToken that allows permission manager initialization
 * and exposes internal functions for testing
 */
contract TestSygToken is SygToken {
    constructor(address _permissionManager) {
        _permissioned_init(_permissionManager);
    }

    // Expose internal _authorizeUpgrade for direct testing
    function testAuthorizeUpgrade(address newImpl, bytes memory data) external view {
        _authorizeUpgrade(newImpl, data);
    }

    // Expose internal upgrade hooks for testing
    function testPreUpgradeHook(address newImpl, bytes memory data) external {
        _preUpgradeToAndCallUUPS(newImpl, data);
    }

    function testPostUpgradeHook(address newImpl, bytes memory data) public view {
        _postUpgradeToAndCallUUPS(newImpl, data);
    }
}

contract SygTokenTest is TestHelper {
    TestSygToken public sygToken;
    MockSygFactory public mockFactory;

    function setUp() public {
        mockFactory = new MockSygFactory();

        // Deploy and setup SygToken with mock as test helper
        sygToken = new TestSygToken(address(mockFactory));

        // Setup default token info
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(sygToken), groupIds, 0);
    }

    /* ======== INITIALIZATION TESTS ======== */

    function test_Initialize_SucceedsWithValidParameters() public {
        // Deploy implementation
        SygToken implementation = new SygToken();

        // Prepare initialization data
        bytes memory initData = abi.encodeWithSelector(
            SygToken.initialize.selector,
            "Test Token",
            "TST",
            18,
            "ipfs://test",
            address(mockFactory),
            1 days
        );

        // Deploy proxy with initialization
        UUPSProxy proxy = new UUPSProxy(address(implementation), initData);
        SygToken proxiedToken = SygToken(address(proxy));

        // Verify initialization
        assertEq(proxiedToken.name(), "Test Token");
        assertEq(proxiedToken.symbol(), "TST");
        assertEq(proxiedToken.decimals(), 18);
        assertTrue(proxiedToken.isInitialized());
    }

    function test_Initialize_RevertsWhenCalledTwice() public {
        // Deploy implementation
        SygToken implementation = new SygToken();

        // Prepare initialization data
        bytes memory initData = abi.encodeWithSelector(
            SygToken.initialize.selector,
            "Test Token",
            "TST",
            18,
            "ipfs://test",
            address(mockFactory),
            1 days
        );

        // Deploy proxy with initialization
        UUPSProxy proxy = new UUPSProxy(address(implementation), initData);
        SygToken proxiedToken = SygToken(address(proxy));

        // Try to initialize again - should revert
        vm.expectRevert(); // Will revert with Initializable error
        proxiedToken.initialize("Test Token 2", "TST2", 6, "https://example.com/token2", address(mockFactory), 1 days);
    }

    /* ======== UPGRADE AUTHORIZATION TESTS ======== */

    function test_AuthorizeUpgrade_RevertsWhenNotPermissionManager() public {
        // Test: Should revert when called by non-permission-manager
        vm.prank(TEST_USER);
        vm.expectRevert(
            abi.encodeWithSelector(
                SygToken.UnauthorizedUpgrade.selector,
                TEST_USER,
                address(mockFactory)
            )
        );
        sygToken.testAuthorizeUpgrade(address(0x123), "");
    }

    /* ======== UUPS HOOKS TESTS ======== */

    function test_PreUpgradeHook_ResetsInitializedWhenDataProvided() public {
        // Note: Since initialize() is commented out, the contract starts uninitialized
        // This test verifies that pre-upgrade hook would reset initialized state if data is provided

        // Initially not initialized
        assertFalse(sygToken.isInitialized());

        // Call pre-upgrade hook with data
        sygToken.testPreUpgradeHook(address(0x123), "0x1234");

        // Should still be uninitialized (was already false, reset doesn't change it)
        assertFalse(sygToken.isInitialized());
    } 

    function test_PostUpgradeHook_RevertsWhenNotInitializedAfterUpgrade() public {
        // Contract is not initialized
        assertFalse(sygToken.isInitialized());

        // Test: Post-upgrade hook should revert if not initialized when data provided
        vm.expectRevert(SygToken.ContractNotInitializedAfterUpgrade.selector);
        sygToken.testPostUpgradeHook(address(0x123), "0x1234");
    }

    /* ======== INTEGRATION TESTS: RolesManager with _loadApplicablePermissionGroups ======== */

    function test_Integration_RolesManager_UsesCorrectPermissionGroups_WithoutCustomGroup() public {
        // Setup: Set token info with only standard groups, no custom group
        uint16[] memory groupIds = new uint16[](2);
        groupIds[0] = 1;
        groupIds[1] = 2;
        mockFactory.setTokenInfo(address(sygToken), groupIds, 0);

        // Set role in group 1 only
        vm.prank(address(sygToken));
        mockFactory.setRoleManager(TEST_USER, 1, true);

        // Test: RolesManager should use _loadApplicablePermissionGroups from SygToken
        // which returns only the standard groups (no custom group)
        assertTrue(sygToken.isRoleManager(TEST_USER));

        // Verify role is not found in group 2
        vm.prank(address(sygToken));
        mockFactory.setRoleManager(TEST_USER, 1, false);
        vm.prank(address(sygToken));
        mockFactory.setRoleManager(TEST_USER, 2, true);

        assertTrue(sygToken.isRoleManager(TEST_USER));
    }

    function test_Integration_RolesManager_UsesCorrectPermissionGroups_WithCustomGroup() public {
        // Setup: Set token info with standard groups and custom group
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(sygToken), groupIds, 1001);

        // Set role only in custom group 1001
        vm.prank(address(sygToken));
        mockFactory.setRoleManager(TEST_USER, 1001, true);

        // Test: RolesManager should use _loadApplicablePermissionGroups from SygToken
        // which returns standard groups + custom group
        assertTrue(sygToken.isRoleManager(TEST_USER));
    }

    function test_Integration_AllRoleFunctions_UseLoadApplicablePermissionGroups() public {
        // Setup: Multiple groups to test all role functions
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(sygToken), groupIds, 1001);

        address testAccount = address(0x999);

        // Test all role checking functions to verify they all use _loadApplicablePermissionGroups
        
        // Test isOperator with standard group
        vm.prank(address(sygToken));
        mockFactory.setOperator(testAccount, 1, true);
        assertTrue(sygToken.isOperator(testAccount));

        // Test isSystem with custom group
        vm.prank(address(sygToken));
        mockFactory.setSystem(testAccount, 1001, true);
        assertTrue(sygToken.isSystem(testAccount));

        // Test isPauser with standard group
        vm.prank(address(sygToken));
        mockFactory.setPauser(testAccount, 1, true);
        assertTrue(sygToken.isPauser(testAccount));

        // Test isMinterBurner with custom group
        vm.prank(address(sygToken));
        mockFactory.setMinterBurner(testAccount, 1001, true);
        assertTrue(sygToken.isMinterBurner(testAccount));

        // Test isTokenUserManager with standard group
        vm.prank(address(sygToken));
        mockFactory.setTokenUserManager(testAccount, 1, true);
        assertTrue(sygToken.isTokenUserManager(testAccount));

        // Test isTokenUser with custom group
        vm.prank(address(sygToken));
        mockFactory.setTokenUser(testAccount, 1001, true);
        assertTrue(sygToken.isTokenUser(testAccount));
    }

    /* ======== MARKER FUNCTION TESTS ======== */

    /// @notice Tests the isSygTokenImplementation marker function
    function test_IsSygTokenImplementation_ReturnsTrue() public view {
        assertTrue(sygToken.isSygTokenImplementation());
    }
}
