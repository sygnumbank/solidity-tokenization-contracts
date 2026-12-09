// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {SygFactory} from "../contracts/SygFactory.sol";
import {SygToken} from "apps/tokenization/SygToken/contracts/SygToken.sol";
import {SygTokenDestroyed} from "apps/tokenization/SygTokenDestroyed/contracts/SygTokenDestroyed.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";
import {UUPSUpgradeable} from "libs/UUPS/UUPSUpgradeable.sol";
import {Initializable} from "libs/Initializable/Initializable.sol";
import {ERC20Core} from "libs/ERC20/ERC20Core.sol";
import {PermissionedCore} from "libs/Permissioned/PermissionedCore.sol";

/**
 * @title MockSynchronousSygToken
 * @notice Mock SygToken that uses UUPSUpgradeable (synchronous) instead of UUPSTimelockUpgradeable
 * @dev This allows testing the synchronous destroy path where upgrades happen immediately
 */
contract MockSynchronousSygToken is Initializable, ERC20Core, PermissionedCore, UUPSUpgradeable {
    string public getTokenURI;

    function initialize(
        string memory _name,
        string memory _symbol,
        uint8 _decimals,
        string memory _tokenURI,
        address _permissionManagerAddress
    ) public onlyProxy initializer {
        _erc20_init(_name, _symbol, _decimals);
        _permissioned_init(_permissionManagerAddress);
        getTokenURI = _tokenURI;
    }

    function _authorizeUpgrade(address, bytes memory) internal view override {
        require(msg.sender == _getPermissionManagerAddress(), "Unauthorized");
    }
}

/**
 * @title TokenManager3Test
 * @notice Tests for TokenManager destroyToken functionality
 */
contract TokenManager3Test is Test {
    SygFactory public sygFactory;
    SygToken public mockTokenImplementation;
    SygTokenDestroyed public mockDestroyedImplementation;
    address public platformAdmin;
    address public roleManager;

    function setUp() public {
        platformAdmin = address(this);
        roleManager = platformAdmin; // Use same address for both roles

        // Deploy implementations
        mockTokenImplementation = new SygToken();
        mockDestroyedImplementation = new SygTokenDestroyed();

        // Deploy SygFactory implementation
        SygFactory factoryImplementation = new SygFactory();

        // Prepare initialization data
        bytes memory initData = abi.encodeWithSelector(
            SygFactory.initialize.selector,
            address(mockTokenImplementation),
            address(mockDestroyedImplementation),
            platformAdmin,
            roleManager,
            1 days
        );

        // Deploy proxy with initialization
        UUPSProxy proxy = new UUPSProxy(address(factoryImplementation), initData);
        sygFactory = SygFactory(address(proxy));

        // Grant OPERATOR role to the test contract so it can deploy tokens
        // PLATFORM_ADMIN and ROLE_MANAGER roles are already set during initialization
        sygFactory.updateOperator(0, platformAdmin, true);
    }

    /* ======== DESTROY TOKEN TESTS ======== */

    function testDestroyTokenInvalidToken() public {
        address invalidToken = address(0x999);

        vm.expectRevert(abi.encodeWithSignature("InvalidToken(address)", invalidToken));
        sygFactory.destroyToken(invalidToken);
    }

    function testDestroyTokenAsynchronousSuccess() public {
        // Deploy a token with timelock delay (asynchronous upgrade)
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        address token = sygFactory.deployToken("Test", "TST", 18, "ipfs://test", groupIds, 1 days);

        // Get the initial implementation
        address initialImpl = SygToken(token).getImplementation();
        assertEq(initialImpl, address(mockTokenImplementation));

        // Record events
        vm.recordLogs();

        // Destroy the token - should schedule the upgrade
        sygFactory.destroyToken(token);

        // Check that TokenDestroyScheduled event was emitted
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bool tokenDestroyScheduledEmitted = false;
        for (uint256 i = 0; i < entries.length; i++) {
            if (entries[i].topics[0] == keccak256("TokenDestroyScheduled(address,address)")) {
                tokenDestroyScheduledEmitted = true;
                assertEq(address(uint160(uint256(entries[i].topics[1]))), token);
                assertEq(address(uint160(uint256(entries[i].topics[2]))), address(mockDestroyedImplementation));
                break;
            }
        }
        assertTrue(tokenDestroyScheduledEmitted, "TokenDestroyScheduled event not emitted");

        // Verify implementation was NOT updated yet (asynchronous)
        address midImpl = SygToken(token).getImplementation();
        assertEq(midImpl, address(mockTokenImplementation));

        // Fast forward past the timelock delay
        vm.warp(block.timestamp + 1 days + 1);

        // Record events for executeTokenUpgrade
        vm.recordLogs();

        // Execute the scheduled upgrade
        sygFactory.executeTokenUpgrade(token);

        // Check that TokenDestroyed event was emitted (not TokenUpgraded)
        entries = vm.getRecordedLogs();
        bool tokenDestroyedEmitted = false;
        bool tokenUpgradedEmitted = false;
        for (uint256 i = 0; i < entries.length; i++) {
            if (entries[i].topics[0] == keccak256("TokenDestroyed(address,address)")) {
                tokenDestroyedEmitted = true;
                assertEq(address(uint160(uint256(entries[i].topics[1]))), token);
                assertEq(address(uint160(uint256(entries[i].topics[2]))), address(mockDestroyedImplementation));
            }
            if (entries[i].topics[0] == keccak256("TokenUpgraded(address,address)")) {
                tokenUpgradedEmitted = true;
            }
        }
        assertTrue(tokenDestroyedEmitted, "TokenDestroyed event not emitted after executeTokenUpgrade");
        assertFalse(tokenUpgradedEmitted, "TokenUpgraded event should not be emitted for destroy operations");

        // Verify implementation was updated after execution
        address finalImpl = SygToken(token).getImplementation();
        assertEq(finalImpl, address(mockDestroyedImplementation));

        // Verify tokenInfo was updated
        (address tokenAddress, , address implAddress, ) = sygFactory.getTokenInfo(token);
        assertEq(tokenAddress, token);
        assertEq(implAddress, address(mockDestroyedImplementation));
    }

    function testUpgradeTokenAsynchronousEmitsTokenUpgraded() public {
        // Deploy a token with timelock delay (asynchronous upgrade)
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        address token = sygFactory.deployToken("Test", "TST", 18, "ipfs://test", groupIds, 1 days);

        // Get the initial implementation
        address initialImpl = SygToken(token).getImplementation();
        assertEq(initialImpl, address(mockTokenImplementation));

        // Create a new implementation (not the destroyed one)
        SygToken newImplementation = new SygToken();

        // Update factory to use the new implementation
        sygFactory.updateSygTokenImplementation(address(newImplementation));

        // Record events
        vm.recordLogs();

        // Upgrade the token - should schedule the upgrade
        sygFactory.upgradeToken(token, "");

        // Check that TokenUpgradeScheduled event was emitted
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bool tokenUpgradeScheduledEmitted = false;
        for (uint256 i = 0; i < entries.length; i++) {
            if (entries[i].topics[0] == keccak256("TokenUpgradeScheduled(address,address)")) {
                tokenUpgradeScheduledEmitted = true;
                assertEq(address(uint160(uint256(entries[i].topics[1]))), token);
                assertEq(address(uint160(uint256(entries[i].topics[2]))), address(newImplementation));
                break;
            }
        }
        assertTrue(tokenUpgradeScheduledEmitted, "TokenUpgradeScheduled event not emitted");

        // Fast forward past the timelock delay
        vm.warp(block.timestamp + 1 days + 1);

        // Record events for executeTokenUpgrade
        vm.recordLogs();

        // Execute the scheduled upgrade
        sygFactory.executeTokenUpgrade(token);

        // Check that TokenUpgraded event was emitted (not TokenDestroyed)
        entries = vm.getRecordedLogs();
        bool tokenUpgradedEmitted = false;
        bool tokenDestroyedEmitted = false;
        for (uint256 i = 0; i < entries.length; i++) {
            if (entries[i].topics[0] == keccak256("TokenUpgraded(address,address)")) {
                tokenUpgradedEmitted = true;
                assertEq(address(uint160(uint256(entries[i].topics[1]))), token);
                assertEq(address(uint160(uint256(entries[i].topics[2]))), address(newImplementation));
            }
            if (entries[i].topics[0] == keccak256("TokenDestroyed(address,address)")) {
                tokenDestroyedEmitted = true;
            }
        }
        assertTrue(tokenUpgradedEmitted, "TokenUpgraded event not emitted after executeTokenUpgrade");
        assertFalse(tokenDestroyedEmitted, "TokenDestroyed event should not be emitted for regular upgrades");

        // Verify implementation was updated after execution
        address finalImpl = SygToken(token).getImplementation();
        assertEq(finalImpl, address(newImplementation));
    }

    function testDestroyTokenSynchronousImmediateSuccess() public {
        // Deploy synchronous token implementation (no timelock)
        MockSynchronousSygToken syncTokenImpl = new MockSynchronousSygToken();

        // Deploy the sync token proxy with factory as permission manager
        bytes memory initData = abi.encodeWithSelector(
            MockSynchronousSygToken.initialize.selector,
            "SyncToken",
            "SYNC",
            18,
            "ipfs://sync",
            address(sygFactory)
        );
        UUPSProxy tokenProxy = new UUPSProxy(address(syncTokenImpl), initData);
        address token = address(tokenProxy);

        // Manually register the token in the factory
        // We need to set up the tokenInfoMap storage directly
        // tokenInfoMap is at storage slot 1 in StorageLayoutV1
        bytes32 tokenInfoSlot = keccak256(abi.encode(token, uint256(1)));

        // TokenInfo struct layout:
        // Slot 0: tokenAddress (20 bytes) + customGroupId (2 bytes)
        // Slot 1: groupIds[16] (32 bytes exactly - 16 uint16s)
        // Slot 2: implementationAddress (20 bytes)

        // Set tokenAddress in slot 0
        vm.store(address(sygFactory), tokenInfoSlot, bytes32(uint256(uint160(token))));

        // Set implementationAddress at slot 2
        bytes32 implSlot = bytes32(uint256(tokenInfoSlot) + 2);
        vm.store(address(sygFactory), implSlot, bytes32(uint256(uint160(address(syncTokenImpl)))));

        // Use the existing mockDestroyedImplementation from setUp as the destroyed impl
        // It's already set in the factory, so we don't need to change it

        // Verify initial state
        address initialImpl = MockSynchronousSygToken(token).getImplementation();
        assertEq(initialImpl, address(syncTokenImpl));

        // Record events
        vm.recordLogs();

        // Destroy the token - should execute immediately (synchronous)
        sygFactory.destroyToken(token);

        // Check that TokenDestroyed event was emitted (not TokenDestroyScheduled)
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bool tokenDestroyedEmitted = false;
        for (uint256 i = 0; i < entries.length; i++) {
            if (entries[i].topics[0] == keccak256("TokenDestroyed(address,address)")) {
                tokenDestroyedEmitted = true;
                assertEq(address(uint160(uint256(entries[i].topics[1]))), token);
                assertEq(address(uint160(uint256(entries[i].topics[2]))), address(mockDestroyedImplementation));
                break;
            }
        }
        assertTrue(tokenDestroyedEmitted, "TokenDestroyed event not emitted");

        // Verify implementation was updated immediately (synchronous)
        address finalImpl = MockSynchronousSygToken(token).getImplementation();
        assertEq(finalImpl, address(mockDestroyedImplementation));

        // Verify tokenInfo was updated
        (address tokenAddress, , address implAddress, ) = sygFactory.getTokenInfo(token);
        assertEq(tokenAddress, token);
        assertEq(implAddress, address(mockDestroyedImplementation));
    }

}
