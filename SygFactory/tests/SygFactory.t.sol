// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../contracts/SygFactory.sol";
import "../contracts/RolesManager.sol";
import "../contracts/storage/StorageLayoutV1.sol";
import {UUPSUpgradeable} from "libs/UUPS/UUPSUpgradeable.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";
import {UUPSUtils} from "libs/UUPS/UUPSUtils.sol";
import "./TestHelper.sol";

contract SygFactoryTest is TestHelper {

    function setUp() public {
        _setUpAddressesAndDeploy();
        // Note: _initializeFactory() is called in individual tests that need it
    }

    /* ======== INITIALIZATION TESTS ======== */

    function test_Initialize_SetsUpRolesCorrectly() public {
        vm.prank(deployer);
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        uint16[] memory defaultGroup = _createDefaultGroupArray();

        // Check that deployer has PLATFORM_ADMIN role (role 3)
        _assertHasRole(deployer, defaultGroup, 3);

        // Check that roleManager has ROLE_MANAGER role (role 4)
        _assertHasRole(roleManager, defaultGroup, 4);
    }

    function test_Initialize_PlatformAdminCanDifferFromCaller() public {
        address actualAdmin = makeAddr("actualAdmin");

        vm.prank(deployer);
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), actualAdmin, roleManager, 1 days);

        uint16[] memory defaultGroup = _createDefaultGroupArray();

        // The explicit _platformAdmin should have the role, not msg.sender
        _assertHasRole(actualAdmin, defaultGroup, 3);
        assertFalse(sygFactory.doesUserHaveRole(defaultGroup, deployer, 3));
    }

    function test_Initialize_ContractMarkedAsInitialized() public {
        assertFalse(sygFactory.isInitialized());

        vm.prank(deployer);
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        assertTrue(sygFactory.isInitialized());
    }

    function test_Initialize_CannotBeCalledTwice() public {
        vm.prank(deployer);
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Try to initialize again
        vm.prank(deployer);
        vm.expectRevert(); // Should revert with CannotReInitialize
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);
    }

    function test_Initialize_RevertsWithZeroAddressImplementation() public {
        vm.prank(deployer);
        vm.expectRevert(); // Reverts with InvalidImplementation from TokenManager
        sygFactory.initialize(address(0), address(mockDestroyedImplementation), deployer, roleManager, 1 days);
    }

    function test_Initialize_RevertsWithInvalidImplementation() public {
        address invalidImpl = makeAddr("invalidImpl");

        vm.prank(deployer);
        vm.expectRevert(); // Reverts with InvalidImplementation from TokenManager
        sygFactory.initialize(invalidImpl, address(mockDestroyedImplementation), deployer, roleManager, 1 days);
    }

    function test_Initialize_RevertsWithZeroAddressDestroyedImplementation() public {
        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(SygFactory.InvalidDestroyedImplementation.selector, address(0)));
        sygFactory.initialize(address(mockTokenImplementation), address(0), deployer, roleManager, 1 days);
    }

    function test_Initialize_RevertsWithInvalidDestroyedImplementation() public {
        address invalidDestroyed = makeAddr("invalidDestroyed");

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(SygFactory.InvalidDestroyedImplementation.selector, invalidDestroyed));
        sygFactory.initialize(address(mockTokenImplementation), invalidDestroyed, deployer, roleManager, 1 days);
    }

    function test_Initialize_RevertsWithZeroAddressPlatformAdmin() public {
        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(SygFactory.InvalidPlatformAdmin.selector, address(0)));
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), address(0), roleManager, 1 days);
    }

    function test_Initialize_RevertsWithZeroAddressRoleManager() public {
        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(SygFactory.InvalidRoleManager.selector, address(0)));
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, address(0), 1 days);
    }

    function test_Initialize_AcceptsValidInputs() public {
        vm.prank(deployer);
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Verify factory is initialized
        assertTrue(sygFactory.isInitialized());

        // Verify implementations are set correctly
        assertEq(sygFactory.getSygTokenImplementation(), address(mockTokenImplementation));
        assertEq(sygFactory.getSygTokenDestroyedImplementation(), address(mockDestroyedImplementation));
    }

    function test_Initialize_InitializesTokenManagerCorrectly() public {
        vm.prank(deployer);
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Check that token implementation was set
        address implAddress = sygFactory.getSygTokenImplementation();
        assertEq(implAddress, address(mockTokenImplementation));
    }

    /* ======== UPGRADE AUTHORIZATION TESTS ======== */

    function test_AuthorizeUpgrade_RevertsWhenUnauthorized() public {
        vm.prank(deployer);
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        address newImpl = makeAddr("newImpl");

        vm.prank(unauthorizedUser);
        vm.expectRevert(); // Should revert due to requiresAuth modifier
        sygFactory.upgradeToAndCall(newImpl, "");
    }

    function test_AuthorizeUpgrade_SucceedsWhenAuthorized() public {
        vm.prank(deployer);
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Create a test contract that exposes internal functions through proxy
        TestSygFactory testSygFactoryImpl = new TestSygFactory();
        UUPSProxy testProxy = new UUPSProxy(address(testSygFactoryImpl), "");
        TestSygFactory testSygFactory = TestSygFactory(address(testProxy));

        vm.prank(deployer);
        testSygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Test that _authorizeUpgrade succeeds when called by authorized user
        vm.prank(deployer);
        testSygFactory.exposeAuthorizeUpgrade(address(0x123), "");
    }

    /* ======== UPGRADE HOOK TESTS ======== */

    function test_PreUpgradeHook_ResetsInitializedState() public {
        vm.prank(deployer);
        sygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Create a test contract that exposes internal functions through proxy
        TestSygFactory testSygFactoryImpl = new TestSygFactory();
        UUPSProxy testProxy = new UUPSProxy(address(testSygFactoryImpl), "");
        TestSygFactory testSygFactory = TestSygFactory(address(testProxy));

        vm.prank(deployer);
        testSygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Verify it's initialized
        assertTrue(testSygFactory.isInitialized());

        // Call the pre-upgrade hook with non-empty data (required to reset)
        bytes memory upgradeData = abi.encodeWithSelector(SygFactory.initialize.selector, address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager);
        vm.prank(deployer);
        testSygFactory.exposePreUpgradeToAndCallUUPS(address(0), upgradeData);

        // Check that initialized state was reset
        assertFalse(testSygFactory.isInitialized());
    }

    function test_PostUpgradeHook_EnforcesReInitializationAfterUpgrade() public {
        // Create a test contract that exposes internal functions through proxy
        TestSygFactory testSygFactoryImpl = new TestSygFactory();
        UUPSProxy testProxy = new UUPSProxy(address(testSygFactoryImpl), "");
        TestSygFactory testSygFactory = TestSygFactory(address(testProxy));

        vm.prank(deployer);
        testSygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Call pre-upgrade hook with non-empty data to reset initialized state
        bytes memory upgradeData = abi.encodeWithSelector(SygFactory.initialize.selector, address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);
        vm.prank(deployer);
        testSygFactory.exposePreUpgradeToAndCallUUPS(address(0), upgradeData);

        // Now call the post-upgrade hook when not initialized - should revert
        vm.expectRevert(SygFactory.ContractNotInitializedAfterUpgrade.selector);
        testSygFactory.exposePostUpgradeToAndCallUUPS(address(0), upgradeData);
    }

    function test_PostUpgradeHook_SucceedsWhenReinitialized() public {
        // Create a test contract that exposes internal functions through proxy
        TestSygFactory testSygFactoryImpl = new TestSygFactory();
        UUPSProxy testProxy = new UUPSProxy(address(testSygFactoryImpl), "");
        TestSygFactory testSygFactory = TestSygFactory(address(testProxy));

        vm.prank(deployer);
        testSygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Call pre-upgrade hook with non-empty data to reset initialized state
        bytes memory upgradeData = abi.encodeWithSelector(SygFactory.initialize.selector, address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);
        vm.prank(deployer);
        testSygFactory.exposePreUpgradeToAndCallUUPS(address(0), upgradeData);

        // Re-initialize
        vm.prank(deployer);
        testSygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Now call the post-upgrade hook - should succeed
        testSygFactory.exposePostUpgradeToAndCallUUPS(address(0), upgradeData);
    }

    function test_PreUpgradeHook_DoesNotResetWithEmptyData() public {
        // Create a test contract that exposes internal functions through proxy
        TestSygFactory testSygFactoryImpl = new TestSygFactory();
        UUPSProxy testProxy = new UUPSProxy(address(testSygFactoryImpl), "");
        TestSygFactory testSygFactory = TestSygFactory(address(testProxy));

        vm.prank(deployer);
        testSygFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Verify it's initialized
        assertTrue(testSygFactory.isInitialized());

        // Call the pre-upgrade hook with empty data
        vm.prank(deployer);
        testSygFactory.exposePreUpgradeToAndCallUUPS(address(0), "");

        // Check that initialized state was NOT reset
        assertTrue(testSygFactory.isInitialized());
    }

    /* ======== FULL UPGRADE FLOW TESTS ======== */

    function test_UpgradeThroughProxy_CoversAuthorizeUpgrade() public {
        // Deploy implementation
        SygFactory implementation = new SygFactory();

        // Deploy proxy with implementation
        UUPSProxy proxy = new UUPSProxy(address(implementation), "");

        // Cast proxy to SygFactory interface
        SygFactory proxiedFactory = SygFactory(address(proxy));

        // Initialize through proxy
        vm.prank(deployer);
        proxiedFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Create a new implementation for upgrade
        SygFactory newImplementation = new SygFactory();

        // Prepare initialization data for the new implementation
        bytes memory initData = abi.encodeWithSelector(SygFactory.initialize.selector, address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Call upgrade through proxy - this will call _authorizeUpgrade on the implementation
        vm.prank(deployer);
        proxiedFactory.upgradeToAndCall(address(newImplementation), initData);

        // Verify the upgrade worked by checking that the contract still responds
        assertTrue(proxiedFactory.isInitialized());

        // Verify deployer still has PLATFORM_ADMIN role after upgrade
        uint16[] memory defaultGroup = _createDefaultGroupArray();
        assertTrue(proxiedFactory.doesUserHaveRole(defaultGroup, deployer, 3));
    }

    function test_UpgradeThroughProxy_PreservesStorageAfterUpgrade() public {
        // Deploy implementation
        SygFactory implementation = new SygFactory();

        // Deploy proxy with implementation
        UUPSProxy proxy = new UUPSProxy(address(implementation), "");

        // Cast proxy to SygFactory interface
        SygFactory proxiedFactory = SygFactory(address(proxy));

        // Initialize through proxy
        vm.prank(deployer);
        proxiedFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Set up proper role hierarchy
        vm.prank(roleManager);
        proxiedFactory.updateOperator(0, operatorWallet, true);

        // Deploy a token before upgrade using operatorWallet
        uint16[] memory groupIds = _createGroupArray(1);
        vm.prank(operatorWallet);
        address tokenBeforeUpgrade = proxiedFactory.deployToken("OldToken", "OLD", 18, "ipfs://old", groupIds, 1 days);

        // Create new implementation
        SygFactory newImplementation = new SygFactory();

        // Upgrade WITHOUT reinitialization (empty data) to truly preserve storage
        vm.prank(deployer);
        proxiedFactory.upgradeToAndCall(address(newImplementation), "");

        // Verify token info is preserved
        (address tokenAddress, , , ) = proxiedFactory.getTokenInfo(tokenBeforeUpgrade);
        assertEq(tokenAddress, tokenBeforeUpgrade);

        // Verify roles are preserved - operatorWallet should still have OPERATOR role
        // No need to re-establish roles since storage is preserved
        vm.prank(operatorWallet);
        address tokenAfterUpgrade = proxiedFactory.deployToken("NewToken", "NEW", 6, "ipfs://new", groupIds, 1 days);
        assertNotEq(tokenAfterUpgrade, address(0));
    }

    function test_UpgradeThroughProxy_AllowsUpgradeWithoutReinitialization() public {
        // Deploy implementation
        SygFactory implementation = new SygFactory();

        // Deploy proxy
        UUPSProxy proxy = new UUPSProxy(address(implementation), "");
        SygFactory proxiedFactory = SygFactory(address(proxy));

        // Initialize
        vm.prank(deployer);
        proxiedFactory.initialize(address(mockTokenImplementation), address(mockDestroyedImplementation), deployer, roleManager, 1 days);

        // Create new implementation
        SygFactory newImplementation = new SygFactory();

        // Upgrade WITHOUT re-initialization data (empty bytes)
        // This should now succeed because _preUpgradeToAndCallUUPS only resets when data.length > 0
        vm.prank(deployer);
        proxiedFactory.upgradeToAndCall(address(newImplementation), "");

        // Verify the upgrade worked and state is preserved
        assertTrue(proxiedFactory.isInitialized());
    }

    /* ======== INTEGRATION TESTS ======== */

    function test_Integration_InitializeAndDeployToken() public {
        _initializeFactory();

        // Deploy a token using the operatorWallet (which has OPERATOR role)
        uint16[] memory groupIds = _createGroupArray(1);
        address token = _deployToken(operatorWallet, "TestToken", "TTK", 18, "ipfs://test", groupIds);

        // Verify token was deployed and registered
        assertNotEq(token, address(0));
        (address tokenAddress, , , ) = sygFactory.getTokenInfo(token);
        assertEq(tokenAddress, token);

        // Verify token has TOKEN role
        uint16[] memory defaultGroup = _createDefaultGroupArray();
        _assertHasRole(token, defaultGroup, 6); // TOKEN role
    }

    function test_Integration_InitializeDeployAndUpgradeToken() public {
        _initializeFactory();

        // Deploy a token using the operatorWallet (which has OPERATOR role)
        uint16[] memory groupIds = _createGroupArray(1);
        address token = _deployToken(operatorWallet, "TestToken", "TTK", 18, "ipfs://test", groupIds);

        // Create and set a new token implementation
        MockSygTokenV2 newTokenImpl = new MockSygTokenV2();
        vm.prank(deployer);
        sygFactory.updateSygTokenImplementation(address(newTokenImpl));

        // Schedule the upgrade without calling initialize (token is already initialized)
        bytes memory upgradeData = "";
        vm.prank(deployer);
        sygFactory.upgradeToken(token, upgradeData);

        // Advance time past the timelock delay (1 day)
        vm.warp(block.timestamp + 1 days + 1);

        // Execute the upgrade
        vm.prank(deployer);
        sygFactory.executeTokenUpgrade(token);

        // Verify token was upgraded
        (, , address implAddress, ) = sygFactory.getTokenInfo(token);
        assertEq(implAddress, address(newTokenImpl));
    }

    function test_Integration_RoleBasedAccessControl() public {
        _initializeFactory();

        // operatorWallet (OPERATOR) can deploy tokens
        uint16[] memory groupIds = _createGroupArray(1);
        address token = _deployToken(operatorWallet, "TestToken", "TTK", 18, "ipfs://test", groupIds);
        assertNotEq(token, address(0));

        // Pure ROLE_MANAGER (without OPERATOR role) cannot deploy tokens (only assign roles)
        address pureRoleManager = makeAddr("pureRoleManager");
        vm.prank(deployer); // PLATFORM_ADMIN can update ROLE_MANAGER
        sygFactory.updateRoleManager(0, pureRoleManager, true);
        
        vm.prank(pureRoleManager);
        vm.expectRevert(); // requiresAuth
        sygFactory.deployToken("TestToken2", "TTK2", 18, "ipfs://test2", groupIds, 1 days);

        // roleManager (ROLE_MANAGER) can enable custom group ID
        vm.prank(roleManager);
        sygFactory.enableCustomGroupId(token);

        // unauthorizedUser cannot enable custom group ID
        vm.prank(unauthorizedUser);
        vm.expectRevert(); // requiresAuth
        sygFactory.enableCustomGroupId(token);

        // deployer (PLATFORM_ADMIN) can upgrade tokens
        MockSygTokenV2 newTokenImpl = new MockSygTokenV2();
        vm.prank(deployer);
        sygFactory.updateSygTokenImplementation(address(newTokenImpl));
    }
}