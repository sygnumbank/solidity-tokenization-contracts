// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../contracts/TokenManager.sol";
import "../contracts/storage/StorageLayout.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";
import "./TestHelper.sol";

/**
 * @title TokenManager1Test
 * @dev Foundry test suite for TokenManager contract - Part 1: Upgrade Token Tests
 */
contract TokenManager1Test is Test {
    TokenManager private tokenManager;
    MockSygTokenV1 private implementationV1;
    MockSygTokenV2 private implementationV2;
    MockSygTokenV3 private implementationV3;

    address private owner;
    address private user1;
    address private tokenAddress;

    string private constant TOKEN_NAME = "TestToken";
    string private constant TOKEN_SYMBOL = "TTK";
    uint8 private constant TOKEN_DECIMALS = 18;
    string private constant TOKEN_URI = "https://example.com/token";

    function setUp() public {
        owner = address(this);
        user1 = vm.addr(1);

        // Deploy implementations
        implementationV1 = new MockSygTokenV1();
        implementationV2 = new MockSygTokenV2();
        implementationV3 = new MockSygTokenV3();

        // Deploy TokenManager
        tokenManager = new TokenManager();

        // For testing, set the required functions as public to bypass auth
        // The PermissionManagerStorage struct is at PERMISSION_MANAGER_CORE_STORAGE_SLOT
        // struct layout: [0] getRolesOnGroup, [1] isPublicFunction, [2] getFunctionRoles
        bytes32 baseSlot = 0x31f703e9d9d60912870f8b3156da76d11cbd7f7db67e551ddf3ac9400fb05e00;
        // isPublicFunction is at offset 1 in the struct, so base for mapping is baseSlot + 1
        uint256 isPublicFunctionBase = uint256(baseSlot) + 1;

        // updateSygTokenImplementation
        bytes4 funcSig = bytes4(keccak256("updateSygTokenImplementation(address)"));
        vm.store(address(tokenManager), keccak256(abi.encode(funcSig, isPublicFunctionBase)), bytes32(uint256(1)));

        // upgradeToken
        bytes4 upgradeSig = bytes4(keccak256("upgradeToken(address,bytes)"));
        vm.store(address(tokenManager), keccak256(abi.encode(upgradeSig, isPublicFunctionBase)), bytes32(uint256(1)));

        // executeTokenUpgrade
        bytes4 executeSig = bytes4(keccak256("executeTokenUpgrade(address)"));
        vm.store(address(tokenManager), keccak256(abi.encode(executeSig, isPublicFunctionBase)), bytes32(uint256(1)));

        // cancelTokenUpgrade
        bytes4 cancelSig = bytes4(keccak256("cancelTokenUpgrade(address)"));
        vm.store(address(tokenManager), keccak256(abi.encode(cancelSig, isPublicFunctionBase)), bytes32(uint256(1)));

        // deployToken - note the uint256 parameter for timelockDelaySeconds
        bytes4 deploySig = bytes4(keccak256("deployToken(string,string,uint8,string,uint16[],uint256)"));
        vm.store(address(tokenManager), keccak256(abi.encode(deploySig, isPublicFunctionBase)), bytes32(uint256(1)));

        // enableCustomGroupId
        bytes4 enableCustomSig = bytes4(keccak256("enableCustomGroupId(address)"));
        vm.store(address(tokenManager), keccak256(abi.encode(enableCustomSig, isPublicFunctionBase)), bytes32(uint256(1)));

        // updateTokenGroupIds
        bytes4 updateGroupSig = bytes4(keccak256("updateTokenGroupIds(address,uint16[])"));
        vm.store(address(tokenManager), keccak256(abi.encode(updateGroupSig, isPublicFunctionBase)), bytes32(uint256(1)));

        // Initialize TokenManager with V1 implementation (this also sets nextCustomGroupId to 1001)
        tokenManager.updateSygTokenImplementation(address(implementationV1));

        // Properly initialize nextCustomGroupId to 1001 (MANUAL_GROUP_RESERVE + 1)
        // Use vm.store with the correct storage layout
        // Storage: slot 0: getSygTokenImplementation (address), slot 1: mapping base, slot 2: nextCustomGroupId
        uint256 nextCustomGroupIdSlot = 2;
        vm.store(address(tokenManager), bytes32(nextCustomGroupIdSlot), bytes32(uint256(1001)));
    }

    /*//////////////////////////////////////////////////////////////
                            UPGRADE TOKEN TESTS
    //////////////////////////////////////////////////////////////*/

    function testUpgradeTokenSuccess() public {
        // First deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Verify initial implementation
        address currentImpl = getImplementation(tokenAddress);
        assertEq(currentImpl, address(implementationV1), "Initial implementation should be V1");

        // Update implementation to V2
        tokenManager.updateSygTokenImplementation(address(implementationV2));

        // Schedule the upgrade - check event emission
        bytes memory upgradeData = "";
        vm.expectEmit(true, true, false, true);
        emit TokenManager.TokenUpgradeScheduled(tokenAddress, address(implementationV2));
        tokenManager.upgradeToken(tokenAddress, upgradeData);

        // Advance time past the timelock delay
        vm.warp(block.timestamp + 1 days + 1);

        // Execute the upgrade
        vm.expectEmit(true, true, false, true);
        emit TokenManager.TokenUpgraded(tokenAddress, address(implementationV2));
        tokenManager.executeTokenUpgrade(tokenAddress);

        // Verify upgrade - implementation address
        address upgradedImpl = getImplementation(tokenAddress);
        assertEq(upgradedImpl, address(implementationV2), "Token proxy should point to V2 implementation");

        // Verify token still functions correctly after upgrade
        MockSygTokenV2 upgradedToken = MockSygTokenV2(tokenAddress);
        assertEq(upgradedToken.name(), TOKEN_NAME, "Token name should persist after upgrade");
        assertEq(upgradedToken.symbol(), TOKEN_SYMBOL, "Token symbol should persist after upgrade");
        assertEq(upgradedToken.decimals(), TOKEN_DECIMALS, "Token decimals should persist after upgrade");
    }

    function testUpgradeTokenWithData() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Verify initial state
        address initialImpl = getImplementation(tokenAddress);
        assertEq(initialImpl, address(implementationV1), "Should start with V1");

        // Update implementation to V2
        tokenManager.updateSygTokenImplementation(address(implementationV2));

        // Prepare upgrade data to call setNewFeature
        uint256 newFeatureValue = 12345;
        bytes memory upgradeData = abi.encodeWithSignature("setNewFeature(uint256)", newFeatureValue);

        // Schedule the upgrade - check event emission
        vm.expectEmit(true, true, false, true);
        emit TokenManager.TokenUpgradeScheduled(tokenAddress, address(implementationV2));
        tokenManager.upgradeToken(tokenAddress, upgradeData);

        // Advance time past the timelock delay
        vm.warp(block.timestamp + 1 days + 1);

        // Execute the upgrade
        vm.expectEmit(true, true, false, true);
        emit TokenManager.TokenUpgraded(tokenAddress, address(implementationV2));
        tokenManager.executeTokenUpgrade(tokenAddress);

        // Verify implementation was upgraded
        address upgradedImpl = getImplementation(tokenAddress);
        assertEq(upgradedImpl, address(implementationV2), "Should be upgraded to V2");

        // Verify the data was executed by checking the new feature value
        MockSygTokenV2 upgradedToken = MockSygTokenV2(tokenAddress);
        assertEq(upgradedToken.newFeature(), newFeatureValue, "Upgrade data should have set new feature");

        // Verify old data persists
        assertEq(upgradedToken.name(), TOKEN_NAME, "Token name should persist");
    }

    function testUpgradeTokenInvalidToken() public {
        address invalidToken = address(0x999);

        // Should revert with InvalidToken error
        vm.expectRevert(abi.encodeWithSelector(TokenManager.InvalidToken.selector, invalidToken));
        tokenManager.upgradeToken(invalidToken, "");
    }

    function testUpgradeTokenNoImplementationChange() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Get initial state
        address implBefore = getImplementation(tokenAddress);
        assertEq(implBefore, address(implementationV1), "Should start with V1");

        // Try to upgrade without changing implementation (should revert with AlreadyUpgraded)
        bytes memory upgradeData = "";

        // Should revert with AlreadyUpgraded error when trying to upgrade to same implementation
        vm.expectRevert(abi.encodeWithSelector(TokenManager.AlreadyUpgraded.selector, address(implementationV1)));
        tokenManager.upgradeToken(tokenAddress, upgradeData);

        // Verify implementation remains the same
        address implAfter = getImplementation(tokenAddress);
        assertEq(implAfter, address(implementationV1), "Implementation should remain V1");
    }

    function testUpgradeTokenUnauthorized() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Update implementation to V2
        tokenManager.updateSygTokenImplementation(address(implementationV2));

        // Store initial implementation to verify it doesn't change
        address implBefore = getImplementation(tokenAddress);

        // Remove the public function permission for upgradeToken to simulate unauthorized access
        bytes32 baseSlot = 0x31f703e9d9d60912870f8b3156da76d11cbd7f7db67e551ddf3ac9400fb05e00;
        uint256 isPublicFunctionBase = uint256(baseSlot) + 1;
        bytes4 upgradeSig = bytes4(keccak256("upgradeToken(address,bytes)"));
        vm.store(address(tokenManager), keccak256(abi.encode(upgradeSig, isPublicFunctionBase)), bytes32(0)); // Remove permission

        // Try to upgrade from unauthorized context (should revert)
        vm.expectRevert(); // Should revert due to requiresAuth - specific error depends on PermissionManager
        tokenManager.upgradeToken(tokenAddress, "");

        // Verify implementation was not changed
        address implAfter = getImplementation(tokenAddress);
        assertEq(implAfter, implBefore, "Implementation should not change on unauthorized upgrade");
    }

    function testUpgradeTokenMultipleUpgrades() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Verify initial state
        address impl0 = getImplementation(tokenAddress);
        assertEq(impl0, address(implementationV1), "Should start with V1");

        // First upgrade to V2
        tokenManager.updateSygTokenImplementation(address(implementationV2));

        // Schedule first upgrade - check event
        vm.expectEmit(true, true, false, true);
        emit TokenManager.TokenUpgradeScheduled(tokenAddress, address(implementationV2));
        tokenManager.upgradeToken(tokenAddress, "");

        // Advance time and execute first upgrade
        vm.warp(block.timestamp + 1 days + 1);
        vm.expectEmit(true, true, false, true);
        emit TokenManager.TokenUpgraded(tokenAddress, address(implementationV2));
        tokenManager.executeTokenUpgrade(tokenAddress);

        // Verify first upgrade
        address impl1 = getImplementation(tokenAddress);
        assertEq(impl1, address(implementationV2), "Should be V2 after first upgrade");

        // Second upgrade to V3
        tokenManager.updateSygTokenImplementation(address(implementationV3));

        // Schedule second upgrade - check event
        vm.expectEmit(true, true, false, true);
        emit TokenManager.TokenUpgradeScheduled(tokenAddress, address(implementationV3));
        tokenManager.upgradeToken(tokenAddress, "");

        // Advance time and execute second upgrade
        vm.warp(block.timestamp + 1 days + 1);
        vm.expectEmit(true, true, false, true);
        emit TokenManager.TokenUpgraded(tokenAddress, address(implementationV3));
        tokenManager.executeTokenUpgrade(tokenAddress);

        // Verify second upgrade
        address impl2 = getImplementation(tokenAddress);
        assertEq(impl2, address(implementationV3), "Should be V3 after second upgrade");

        // Verify token still functions and name persists
        MockSygTokenV3 finalToken = MockSygTokenV3(tokenAddress);
        assertEq(finalToken.name(), TOKEN_NAME, "Token name should persist through multiple upgrades");
    }

    function testUpgradeTokenWithInvalidData() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Update implementation to V2
        tokenManager.updateSygTokenImplementation(address(implementationV2));

        // Prepare invalid upgrade data (function that doesn't exist)
        bytes memory invalidUpgradeData = abi.encodeWithSignature("nonExistentFunction(uint256)", 123);

        // Schedule the upgrade (this should succeed)
        tokenManager.upgradeToken(tokenAddress, invalidUpgradeData);

        // Advance time past the timelock delay
        vm.warp(block.timestamp + 1 days + 1);

        // Execute should fail due to invalid function call
        vm.expectRevert();
        tokenManager.executeTokenUpgrade(tokenAddress);
    }

    function testCancelTokenUpgradeSuccess() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Update implementation to V2
        tokenManager.updateSygTokenImplementation(address(implementationV2));

        // Schedule the upgrade
        tokenManager.upgradeToken(tokenAddress, "");

        // Verify upgrade is scheduled (implementation still V1)
        address implBefore = getImplementation(tokenAddress);
        assertEq(implBefore, address(implementationV1), "Implementation should still be V1 before execution");

        // Cancel the upgrade - check event emission
        vm.expectEmit(true, false, false, true);
        emit TokenManager.TokenUpgradeCanceled(tokenAddress);
        tokenManager.cancelTokenUpgrade(tokenAddress);

        // Advance time past the delay
        vm.warp(block.timestamp + 1 days + 1);

        // Try to execute the canceled upgrade - should fail
        vm.expectRevert();
        tokenManager.executeTokenUpgrade(tokenAddress);

        // Verify implementation is still V1
        address implAfter = getImplementation(tokenAddress);
        assertEq(implAfter, address(implementationV1), "Implementation should remain V1 after cancellation");
    }

    function testCancelTokenUpgradeInvalidToken() public {
        address invalidToken = address(0x999);

        // Should revert with InvalidToken error
        vm.expectRevert(abi.encodeWithSelector(TokenManager.InvalidToken.selector, invalidToken));
        tokenManager.cancelTokenUpgrade(invalidToken);
    }

    function testCancelTokenUpgradeUnauthorized() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Update implementation to V2
        tokenManager.updateSygTokenImplementation(address(implementationV2));

        // Schedule the upgrade
        tokenManager.upgradeToken(tokenAddress, "");

        // Remove the public function permission for cancelTokenUpgrade
        bytes32 baseSlot = 0x31f703e9d9d60912870f8b3156da76d11cbd7f7db67e551ddf3ac9400fb05e00;
        uint256 isPublicFunctionBase = uint256(baseSlot) + 1;
        bytes4 cancelSig = bytes4(keccak256("cancelTokenUpgrade(address)"));
        vm.store(address(tokenManager), keccak256(abi.encode(cancelSig, isPublicFunctionBase)), bytes32(0)); // Remove permission

        // Try to cancel from unauthorized context (should revert)
        vm.expectRevert(); // Should revert due to requiresAuth
        tokenManager.cancelTokenUpgrade(tokenAddress);
    }

    function testCancelTokenUpgradeNoUpgradeScheduled() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Try to cancel when no upgrade is scheduled - should revert
        vm.expectRevert();
        tokenManager.cancelTokenUpgrade(tokenAddress);
    }

    function testExecuteTokenUpgradeInvalidToken() public {
        address invalidToken = address(0x999);

        // Should revert with InvalidToken error
        vm.expectRevert(abi.encodeWithSelector(TokenManager.InvalidToken.selector, invalidToken));
        tokenManager.executeTokenUpgrade(invalidToken);
    }

    function testExecuteTokenUpgradeUnauthorized() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Update implementation to V2
        tokenManager.updateSygTokenImplementation(address(implementationV2));

        // Schedule the upgrade
        tokenManager.upgradeToken(tokenAddress, "");

        // Advance time past the delay
        vm.warp(block.timestamp + 1 days + 1);

        // Remove the public function permission for executeTokenUpgrade
        bytes32 baseSlot = 0x31f703e9d9d60912870f8b3156da76d11cbd7f7db67e551ddf3ac9400fb05e00;
        uint256 isPublicFunctionBase = uint256(baseSlot) + 1;
        bytes4 executeSig = bytes4(keccak256("executeTokenUpgrade(address)"));
        vm.store(address(tokenManager), keccak256(abi.encode(executeSig, isPublicFunctionBase)), bytes32(0)); // Remove permission

        // Try to execute from unauthorized context (should revert)
        vm.expectRevert(); // Should revert due to requiresAuth
        tokenManager.executeTokenUpgrade(tokenAddress);
    }

    function testExecuteTokenUpgradeNoUpgradeScheduled() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Try to execute when no upgrade is scheduled - should revert
        vm.expectRevert();
        tokenManager.executeTokenUpgrade(tokenAddress);
    }

    function testExecuteTokenUpgradeBeforeTimelockExpired() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        tokenAddress = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Update implementation to V2
        tokenManager.updateSygTokenImplementation(address(implementationV2));

        // Schedule the upgrade
        tokenManager.upgradeToken(tokenAddress, "");

        // Try to execute before timelock expires (advance only 12 hours instead of 1 day)
        vm.warp(block.timestamp + 12 hours);

        // Should revert because timelock hasn't expired
        vm.expectRevert();
        tokenManager.executeTokenUpgrade(tokenAddress);

        // Verify implementation is still V1
        address impl = getImplementation(tokenAddress);
        assertEq(impl, address(implementationV1), "Implementation should remain V1 before timelock expires");
    }

    function testUpgradeTokenWithInvalidGetImplementation() public {
        // Create a mock token that returns invalid data from getImplementation()
        MockTokenWithInvalidGetImplementation mockToken = new MockTokenWithInvalidGetImplementation(address(tokenManager));

        // Register this token in the tokenManager by directly manipulating storage
        // Storage layout: slot 0: getSygTokenImplementation (address), slot 1: mapping base, slot 2: nextCustomGroupId
        uint256 mappingSlot = 1;
        bytes32 tokenSlot = keccak256(abi.encode(address(mockToken), mappingSlot));

        // Set tokenAddress in the tokenInfoMap
        vm.store(address(tokenManager), tokenSlot, bytes32(uint256(uint160(address(mockToken)))));

        // Set groupIds (first element is count, rest are IDs)
        bytes32 groupIdsSlot = bytes32(uint256(tokenSlot) + 1);
        vm.store(address(tokenManager), groupIdsSlot, bytes32(uint256(1))); // count = 1
        vm.store(address(tokenManager), bytes32(uint256(groupIdsSlot) + 1), bytes32(uint256(1))); // groupId = 1

        // Set implementation info
        bytes32 implInfoSlot = bytes32(uint256(tokenSlot) + 17); // After 16 uint16 slots for groupIds
        vm.store(address(tokenManager), implInfoSlot, bytes32(uint256(uint160(address(implementationV1))))); // address
        vm.store(address(tokenManager), bytes32(uint256(implInfoSlot) + 1), bytes32(uint256(1))); // version

        // Update implementation to V2
        tokenManager.updateSygTokenImplementation(address(implementationV2));

        // Upgrade the token - should emit TokenUpgradeScheduled since getImplementation returns invalid data
        vm.expectEmit(true, true, false, true);
        emit TokenManager.TokenUpgradeScheduled(address(mockToken), address(implementationV2));
        tokenManager.upgradeToken(address(mockToken), "");
    }

    // Helper function to get implementation address from proxy
    function getImplementation(address proxy) internal view returns (address) {
        bytes32 slot = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;
        return address(uint160(uint256(vm.load(proxy, slot))));
    }
}
