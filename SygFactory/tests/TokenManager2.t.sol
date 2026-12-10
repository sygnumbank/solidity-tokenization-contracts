// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../contracts/TokenManager.sol";
import "../contracts/storage/StorageLayout.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";
import "./TestHelper.sol";

/**
 * @title TokenManager2Test
 * @dev Foundry test suite for TokenManager contract - Part 2: Custom Group ID, Implementation, and Deploy Tests
 */
contract TokenManager2Test is Test {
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
                        CUSTOM GROUP ID TESTS
    //////////////////////////////////////////////////////////////*/

    function testEnableCustomGroupIdSuccess() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        address token = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Verify initial customGroupId is 0
        (, , , uint16 initialCustomGroupId) = tokenManager.getTokenInfo(token);
        assertEq(initialCustomGroupId, 0, "Initial customGroupId should be 0");

        // Enable custom group ID
        vm.expectEmit(true, false, false, true);
        emit TokenManager.CustomGroupIdEnabled(token, 1001);
        tokenManager.enableCustomGroupId(token);

        // Verify customGroupId was set
        (, , , uint16 customGroupId) = tokenManager.getTokenInfo(token);
        assertEq(customGroupId, 1001, "CustomGroupId should be set to 1001");
    }

    function testEnableCustomGroupIdMultipleTokens() public {
        // Deploy first token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        address token1 = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Deploy second token
        address token2 = tokenManager.deployToken(
            "Token2",
            "TKN2",
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Enable custom group ID for first token
        tokenManager.enableCustomGroupId(token1);
        (, , , uint16 customGroupId1) = tokenManager.getTokenInfo(token1);
        assertEq(customGroupId1, 1001, "First token should get customGroupId 1001");

        // Enable custom group ID for second token
        vm.expectEmit(true, false, false, true);
        emit TokenManager.CustomGroupIdEnabled(token2, 1002);
        tokenManager.enableCustomGroupId(token2);
        (, , , uint16 customGroupId2) = tokenManager.getTokenInfo(token2);
        assertEq(customGroupId2, 1002, "Second token should get customGroupId 1002");
    }

    function testEnableCustomGroupIdInvalidToken() public {
        address invalidToken = address(0x999);

        // Should revert with InvalidToken error
        vm.expectRevert(abi.encodeWithSelector(TokenManager.InvalidToken.selector, invalidToken));
        tokenManager.enableCustomGroupId(invalidToken);
    }

    function testEnableCustomGroupIdUnauthorized() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        address token = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Remove the public function permission for enableCustomGroupId
        bytes32 baseSlot = 0x31f703e9d9d60912870f8b3156da76d11cbd7f7db67e551ddf3ac9400fb05e00;
        uint256 isPublicFunctionBase = uint256(baseSlot) + 1;
        bytes4 enableCustomSig = bytes4(keccak256("enableCustomGroupId(address)"));
        vm.store(address(tokenManager), keccak256(abi.encode(enableCustomSig, isPublicFunctionBase)), bytes32(0)); // Remove permission

        // Try to enable custom group ID from unauthorized context
        vm.expectRevert(); // Should revert due to requiresAuth
        tokenManager.enableCustomGroupId(token);

        // Verify customGroupId was not changed
        (, , , uint16 customGroupId) = tokenManager.getTokenInfo(token);
        assertEq(customGroupId, 0, "CustomGroupId should remain 0");
    }

    function testEnableCustomGroupIdAlreadyEnabled() public {
        // Deploy a token
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        address token = tokenManager.deployToken(
            TOKEN_NAME,
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            TOKEN_URI,
            groupIds,
            1 days
        );

        // Enable custom group ID first time
        tokenManager.enableCustomGroupId(token);
        (, , , uint16 customGroupId1) = tokenManager.getTokenInfo(token);
        assertEq(customGroupId1, 1001, "Should be set to 1001");

        // Try to enable again - should revert with CustomGroupIdAlreadyEnabled
        vm.expectRevert(abi.encodeWithSelector(TokenManager.CustomGroupIdAlreadyEnabled.selector, token));
        tokenManager.enableCustomGroupId(token);
        (, , , uint16 customGroupId2) = tokenManager.getTokenInfo(token);
        assertEq(customGroupId2, 1001, "CustomGroupId should remain 1001");
    }

    /* ======== UPDATE SYGTOKEN IMPLEMENTATION TESTS ======== */

    function testUpdateSygTokenImplementationSuccess() public {
        MockSygTokenV2 newImpl = new MockSygTokenV2();

        tokenManager.updateSygTokenImplementation(address(newImpl));

        address implAddress = tokenManager.getSygTokenImplementation();
        assertEq(implAddress, address(newImpl));
    }

    function testUpdateSygTokenImplementationInvalidImplementation() public {
        address invalidImpl = address(0x123);

        vm.expectRevert(); // InvalidImplementation
        tokenManager.updateSygTokenImplementation(invalidImpl);
    }

    function testUpdateSygTokenImplementationZeroAddress() public {
        vm.expectRevert(); // InvalidImplementation
        tokenManager.updateSygTokenImplementation(address(0));
    }

    function testUpdateSygTokenImplementationSameImplementation() public {
        // Get the current implementation (set in setUp to implementationV1)
        address currentImpl = tokenManager.getSygTokenImplementation();
        assertEq(currentImpl, address(implementationV1), "Current implementation should be V1");

        // Try to update to the same implementation - should revert
        vm.expectRevert(abi.encodeWithSelector(TokenManager.SameImplementation.selector, address(implementationV1)));
        tokenManager.updateSygTokenImplementation(address(implementationV1));
    }

    /* ======== UPDATE TOKEN GROUP IDS TESTS ======== */

    function testUpdateTokenGroupIdsSuccess() public {
        // Deploy a token first
        uint16[] memory initialGroupIds = new uint16[](1);
        initialGroupIds[0] = 1;
        address token = tokenManager.deployToken(TOKEN_NAME, TOKEN_SYMBOL, TOKEN_DECIMALS, TOKEN_URI, initialGroupIds, 1 days);

        // Update group IDs
        uint16[] memory newGroupIds = new uint16[](2);
        newGroupIds[0] = 2;
        newGroupIds[1] = 3;

        tokenManager.updateTokenGroupIds(token, newGroupIds);
    }

    function testUpdateTokenGroupIdsInvalidToken() public {
        address invalidToken = address(0x999);
        uint16[] memory newGroupIds = new uint16[](1);
        newGroupIds[0] = 2;

        vm.expectRevert(abi.encodeWithSelector(TokenManager.InvalidToken.selector, invalidToken));
        tokenManager.updateTokenGroupIds(invalidToken, newGroupIds);
    }

    function testUpdateTokenGroupIdsEmptyArray() public {
        // Deploy a token first
        uint16[] memory initialGroupIds = new uint16[](1);
        initialGroupIds[0] = 1;
        address token = tokenManager.deployToken(TOKEN_NAME, TOKEN_SYMBOL, TOKEN_DECIMALS, TOKEN_URI, initialGroupIds, 1 days);

        // Update to empty array
        uint16[] memory emptyGroupIds = new uint16[](0);

        tokenManager.updateTokenGroupIds(token, emptyGroupIds);
    }

    /* ======== DEPLOY TOKEN TESTS ======== */

    function testDeployTokenMultipleGroupIds() public {
        uint16[] memory groupIds = new uint16[](3);
        groupIds[0] = 1;
        groupIds[1] = 5;
        groupIds[2] = 10;

        address token = tokenManager.deployToken("MultiGroupToken", "MGT", 18, "ipfs://multi", groupIds, 1 days);

        assertNotEq(token, address(0));
        (address retrievedTokenAddress, , , ) = tokenManager.getTokenInfo(token);
        assertEq(retrievedTokenAddress, token);
    }

    function testDeployTokenDifferentDecimals() public {
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;

        address token1 = tokenManager.deployToken("Token1", "TK1", 6, "ipfs://tk1", groupIds, 1 days);
        address token2 = tokenManager.deployToken("Token2", "TK2", 8, "ipfs://tk2", groupIds, 1 days);
        address token3 = tokenManager.deployToken("Token3", "TK3", 18, "ipfs://tk3", groupIds, 1 days);

        assertNotEq(token1, address(0));
        assertNotEq(token2, address(0));
        assertNotEq(token3, address(0));
        assertTrue(token1 != token2 && token2 != token3 && token1 != token3);
    }

    function testDeployTokenTooManyGroupIds() public {
        // Create array with 16 group IDs (exceeds MAX_GROUP_IDS = 15)
        uint16[] memory groupIds = new uint16[](16);
        for (uint i = 0; i < 16; i++) {
            groupIds[i] = uint16(i + 1);
        }

        vm.expectRevert(abi.encodeWithSelector(TokenManager.TooManyGroupIds.selector, 16, 15));
        tokenManager.deployToken("TestToken", "TEST", 18, "ipfs://test", groupIds, 1 days);
    }

    function testUpdateTokenGroupIdsTooManyGroupIds() public {
        // First deploy a token with valid groupIds
        uint16[] memory validGroupIds = new uint16[](1);
        validGroupIds[0] = 1;
        address token = tokenManager.deployToken("TestToken", "TEST", 18, "ipfs://test", validGroupIds, 1 days);

        // Try to update with 16 group IDs (exceeds MAX_GROUP_IDS = 15)
        uint16[] memory tooManyGroupIds = new uint16[](16);
        for (uint i = 0; i < 16; i++) {
            tooManyGroupIds[i] = uint16(i + 1);
        }

        vm.expectRevert(abi.encodeWithSelector(TokenManager.TooManyGroupIds.selector, 16, 15));
        tokenManager.updateTokenGroupIds(token, tooManyGroupIds);
    }

    function testDeployTokenInvalidManualGroupId() public {
        // Try to deploy with a group ID > 1000 (reserved for custom groups)
        uint16[] memory invalidGroupIds = new uint16[](1);
        invalidGroupIds[0] = 1001; // Custom group ID range starts at 1001

        vm.expectRevert(abi.encodeWithSelector(TokenManager.InvalidManualGroupId.selector, 1001, 1000));
        tokenManager.deployToken("TestToken", "TEST", 18, "ipfs://test", invalidGroupIds, 1 days);
    }

    function testDeployTokenRevertWithGroupZero() public {
        // Try to deploy with group ID 0 (reserved for factory)
        uint16[] memory groupIdsWithZero = new uint16[](1);
        groupIdsWithZero[0] = 0;

        vm.expectRevert(abi.encodeWithSelector(TokenManager.GroupZeroReservedForFactory.selector));
        tokenManager.deployToken("TestToken", "TEST", 18, "ipfs://test", groupIdsWithZero, 1 days);
    }

    function testDeployTokenRevertWithMultipleGroupIdsIncludingZero() public {
        // Try to deploy with multiple group IDs including group 0
        uint16[] memory groupIds = new uint16[](3);
        groupIds[0] = 1;
        groupIds[1] = 0; // Group 0 in the middle
        groupIds[2] = 2;

        vm.expectRevert(abi.encodeWithSelector(TokenManager.GroupZeroReservedForFactory.selector));
        tokenManager.deployToken("TestToken", "TEST", 18, "ipfs://test", groupIds, 1 days);
    }

    function testUpdateTokenGroupIdsInvalidManualGroupId() public {
        // First deploy a token with valid groupIds
        uint16[] memory validGroupIds = new uint16[](1);
        validGroupIds[0] = 1;
        address token = tokenManager.deployToken("TestToken", "TEST", 18, "ipfs://test", validGroupIds, 1 days);

        // Try to update with a group ID > 1000 (reserved for custom groups)
        uint16[] memory invalidGroupIds = new uint16[](2);
        invalidGroupIds[0] = 500; // Valid manual group ID
        invalidGroupIds[1] = 1001; // Invalid - custom group ID range

        vm.expectRevert(abi.encodeWithSelector(TokenManager.InvalidManualGroupId.selector, 1001, 1000));
        tokenManager.updateTokenGroupIds(token, invalidGroupIds);
    }

    function testUpdateTokenGroupIdsRevertWithGroupZero() public {
        // First deploy a token with valid groupIds
        uint16[] memory validGroupIds = new uint16[](1);
        validGroupIds[0] = 1;
        address token = tokenManager.deployToken("TestToken", "TEST", 18, "ipfs://test", validGroupIds, 1 days);

        // Try to update with group ID 0 (reserved for factory)
        uint16[] memory groupIdsWithZero = new uint16[](1);
        groupIdsWithZero[0] = 0;

        vm.expectRevert(abi.encodeWithSelector(TokenManager.GroupZeroReservedForFactory.selector));
        tokenManager.updateTokenGroupIds(token, groupIdsWithZero);
    }

    function testUpdateTokenGroupIdsRevertWithMultipleIncludingZero() public {
        // First deploy a token with valid groupIds
        uint16[] memory validGroupIds = new uint16[](1);
        validGroupIds[0] = 1;
        address token = tokenManager.deployToken("TestToken", "TEST", 18, "ipfs://test", validGroupIds, 1 days);

        // Try to update with multiple group IDs including group 0
        uint16[] memory groupIds = new uint16[](3);
        groupIds[0] = 2;
        groupIds[1] = 3;
        groupIds[2] = 0; // Group 0 at the end

        vm.expectRevert(abi.encodeWithSelector(TokenManager.GroupZeroReservedForFactory.selector));
        tokenManager.updateTokenGroupIds(token, groupIds);
    }

    /* ======== SYNCHRONOUS UPGRADE TESTS ======== */

    function testUpgradeTokenSynchronousUpgrade() public {
        // Deploy synchronous token implementations
        MockSygTokenSynchronous syncImplV1 = new MockSygTokenSynchronous();
        
        // Update to use synchronous implementation
        tokenManager.updateSygTokenImplementation(address(syncImplV1));
        
        // Deploy a token with synchronous implementation
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        address token = tokenManager.deployToken(
            "SyncToken",
            "SYNC",
            18,
            "ipfs://sync",
            groupIds,
            1 days
        );
        
        // Verify initial implementation
        address currentImpl = getImplementation(token);
        assertEq(currentImpl, address(syncImplV1), "Initial implementation should be sync V1");
        
        // Create a second version of synchronous implementation
        MockSygTokenSynchronous syncImplV2 = new MockSygTokenSynchronous();
        tokenManager.updateSygTokenImplementation(address(syncImplV2));
        
        // Upgrade to V2 - should complete immediately (synchronous)
        bytes memory upgradeData = "";
        vm.expectEmit(true, true, false, true);
        emit TokenManager.TokenUpgraded(token, address(syncImplV2));
        tokenManager.upgradeToken(token, upgradeData);
        
        // Verify upgrade completed immediately
        address upgradedImpl = getImplementation(token);
        assertEq(upgradedImpl, address(syncImplV2), "Token should be upgraded to sync V2 immediately");
    }

    // Helper function to get implementation address from proxy
    function getImplementation(address proxy) internal view returns (address) {
        bytes32 slot = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;
        return address(uint160(uint256(vm.load(proxy, slot))));
    }
}
