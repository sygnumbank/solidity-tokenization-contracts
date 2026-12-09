// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import 'forge-std/Test.sol';
import {UUPSTimelockUpgradeable} from 'libs/UUPS/UUPSTimelockUpgradeable.sol';
import {UUPSTimelockUpgradeableCore} from 'libs/UUPS/UUPSTimelockUpgradeableCore.sol';
import {UUPSProxy} from 'apps/UUPSProxy/contracts/UUPSProxy.sol';
import {Timelock} from 'libs/Timelock/Timelock.sol';
import {TimelockCore} from 'libs/Timelock/TimelockCore.sol';

/// @title MockUUPSTimelockUpgradeable
/// @notice Minimal mock for testing UUPSTimelockUpgradeable
contract MockUUPSTimelockUpgradeable is UUPSTimelockUpgradeable {
    function initialize(uint256 _delay) public {
        _UUPSTimelock_init(_delay);
    }
    function _authorizeUpgrade(
        address _newImplementation,
        bytes memory _data
    ) internal view override {}

    /// @notice Helper function to schedule operations with custom data for testing
    function scheduleOperationForTest(
        address _target,
        bytes memory _data,
        uint256 _executionTime
    ) public returns (bytes32) {
        return _scheduleOperation(_target, _data, _executionTime);
    }
}

/// @title MaliciousImpl
/// @notice Used to test reentrancy scenarios
contract MaliciousImpl is UUPSTimelockUpgradeable {
    function attack() external {
        executeUpgrade();
    }
    function _authorizeUpgrade(
        address _newImplementation,
        bytes memory _data
    ) internal view override {}
}

/// @title UUPSTimelockUpgradeableTest
/// @notice Foundry test suite for UUPSTimelockUpgradeable
contract UUPSTimelockUpgradeableTest is Test {
    // --- Constants ---
    bytes32 private constant UUPS_TIMELOCK_UPGRADEABLE_CORE_STORAGE_SLOT =
        0x2c9356b94ada349e65b0a691cd15e24beddfc13e05a26de25d9c64509c824400;
    uint256 public constant DELAY = 1 days;

    // --- State variables (sorted alphabetically) ---
    bytes initData;
    MockUUPSTimelockUpgradeable implementation;
    MockUUPSTimelockUpgradeable newImplementation;
    UUPSProxy proxy;
    MockUUPSTimelockUpgradeable proxyAsTimelock;

    // --- Setup ---

    /// @notice Deploys contracts and initializes proxy for each test
    function setUp() public {
        implementation = new MockUUPSTimelockUpgradeable();
        newImplementation = new MockUUPSTimelockUpgradeable();
        initData = abi.encodeWithSignature('initialize(uint256)', DELAY);
        proxy = new UUPSProxy(address(implementation), initData);
        proxyAsTimelock = MockUUPSTimelockUpgradeable(address(proxy));
    }

    // --- Helpers ---

    /// @notice Schedules an upgrade via the proxy
    function _scheduleUpgrade(address impl, bytes memory data) internal {
        proxyAsTimelock.upgradeToAndCall(impl, data);
    }

    /// @notice Advances time past the timelock delay
    function _warpToAfterDelay() internal {
        vm.warp(block.timestamp + DELAY + 1);
    }

    // --- Initialization Tests ---

    /// @notice Ensures the contract is not upgrading after deployment
    function testInitialState_NotUpgrading() public view {
        bytes32 opHash = vm.load(
            address(implementation),
            UUPS_TIMELOCK_UPGRADEABLE_CORE_STORAGE_SLOT
        );
        assertEq(opHash, bytes32(0), 'Should not be upgrading initially');
    }

    // --- Scheduling Tests ---

    /// @notice Emits Queued event when scheduling an upgrade
    function test_ScheduleUpgrade_EmitsQueuedEvent() public {
        vm.expectEmit(false, false, false, false);
        emit TimelockCore.Queued(bytes32('0x'), address(proxy), 0, bytes('0x'), 0);
        _scheduleUpgrade(address(newImplementation), '');
    }

    /// @notice Sets operationId after scheduling an upgrade
    function test_ScheduleUpgrade_SetsOperationId() public {
        _scheduleUpgrade(address(newImplementation), '');
        bytes32 opHash = vm.load(
            address(proxyAsTimelock),
            UUPS_TIMELOCK_UPGRADEABLE_CORE_STORAGE_SLOT
        );
        assertNotEq(
            opHash,
            bytes32(0),
            'OperationId should be set after scheduling'
        );
    }

    /// @notice Reverts if scheduling while already upgrading
    function test_RevertIf_MultipleScheduling() public {
        _scheduleUpgrade(address(newImplementation), '');
        vm.expectRevert(UUPSTimelockUpgradeableCore.AlreadyUpgrading.selector);
        _scheduleUpgrade(address(newImplementation), '');
    }

    // --- Finalization Tests ---

    /// @notice Finalizes upgrade after delay and clears operationId
    function test_FinalizeUpgrade_SucceedsAfterDelay() public {
        _scheduleUpgrade(address(newImplementation), '');
        _warpToAfterDelay();
        proxyAsTimelock.executeUpgrade();
        bytes32 opHash = vm.load(
            address(proxyAsTimelock),
            UUPS_TIMELOCK_UPGRADEABLE_CORE_STORAGE_SLOT
        );
        assertEq(
            opHash,
            bytes32(0),
            'OperationId should be cleared after finalization'
        );
    }

    /// @notice Reverts if finalizing upgrade before delay
    function test_RevertIf_FinalizeUpgrade_TooEarly() public {
        _scheduleUpgrade(address(newImplementation), '');
        vm.expectRevert(TimelockCore.TimelockNotReached.selector);
        proxyAsTimelock.executeUpgrade();
    }

    /// @notice Reverts if finalizing with no upgrade scheduled
    function test_RevertIf_FinalizeUpgrade_NoUpgradeScheduled() public {
        vm.expectRevert(UUPSTimelockUpgradeableCore.NoUpgradeScheduled.selector);
        proxyAsTimelock.executeUpgrade();
    }

    // --- Cancellation Tests ---

    /// @notice Cancels a scheduled upgrade and clears operationId
    function test_CancelUpgrade_Succeeds() public {
        _scheduleUpgrade(address(newImplementation), '');
        proxyAsTimelock.cancelUpgrade();
        bytes32 opHash = vm.load(
            address(proxyAsTimelock),
            UUPS_TIMELOCK_UPGRADEABLE_CORE_STORAGE_SLOT
        );
        assertEq(
            opHash,
            bytes32(0),
            'OperationId should be cleared after cancellation'
        );
    }

    /// @notice Reverts if cancelling with no upgrade scheduled
    function test_RevertIf_CancelUpgrade_NoUpgradeScheduled() public {
        vm.expectRevert(UUPSTimelockUpgradeableCore.NoUpgradeScheduled.selector);
        proxyAsTimelock.cancelUpgrade();
    }

    // --- Reentrancy Tests ---

    /// @notice Reverts if reentrancy is attempted during upgrade execution
    function test_RevertIf_ReentrancyOnExecuteScheduledOperation() public {
        MaliciousImpl malicious = new MaliciousImpl();
        bytes memory data = abi.encodeWithSignature('attack()');
        _scheduleUpgrade(address(malicious), data);
        _warpToAfterDelay();
        vm.expectRevert(); // Expect revert due to reentrancy protection
        proxyAsTimelock.executeUpgrade();
    }

    // --- Access Control Tests ---

    /// @notice Reverts if callUpgradeToAndCallUUPS is called externally by a random user
    function test_RevertIf_PublicCallExecuteUpgrade() public {
        address randomUser = makeAddr('randomUser');
        vm.prank(randomUser);
        vm.expectRevert(UUPSTimelockUpgradeableCore.UnAuthorizedCall.selector);
        proxyAsTimelock.callUpgradeToAndCallUUPS(address(newImplementation), initData);
    }

    /// @notice Reverts if callUpgradeToAndCallUUPS is called by the implementation contract
    function test_RevertIf_PublicCallExecuteUpgradeAsImplementation() public {
        vm.prank(address(implementation));
        vm.expectRevert(UUPSTimelockUpgradeableCore.UnAuthorizedCall.selector);
        proxyAsTimelock.callUpgradeToAndCallUUPS(address(newImplementation), initData);
    }

    // --- Delay/Edge Case Tests ---

    /// @notice Reverts if initializing with zero delay
    function test_RevertsIf_InitializeWithZeroDelay() public {
        MockUUPSTimelockUpgradeable implementationTest = new MockUUPSTimelockUpgradeable();
        bytes memory zeroDelayInitData = abi.encodeWithSignature('initialize(uint256)', 0);
        vm.expectRevert(UUPSTimelockUpgradeableCore.InvalidDelay.selector);
        new UUPSProxy(address(implementationTest), zeroDelayInitData);
    }

    /// @notice Reverts if scheduling upgrade with invalid delay
    function test_RevertsIf_InvalidDelayUpgradeToAndCall() public {
        MockUUPSTimelockUpgradeable implementationTest = new MockUUPSTimelockUpgradeable();
        UUPSProxy proxyTest = new UUPSProxy(address(implementationTest), '');
        vm.expectRevert(TimelockCore.InvalidTimestamp.selector);
        MockUUPSTimelockUpgradeable(address(proxyTest)).upgradeToAndCall(
            address(newImplementation),
            initData
        );
    }

    /// @notice Reverts if finalizing upgrade before delay has elapsed
    function test_RevertsIf_EarlyFinalizeUpgradeToAndCall() public {
        _scheduleUpgrade(address(newImplementation), '');
        vm.warp(block.timestamp + 1);
        vm.expectRevert(TimelockCore.TimelockNotReached.selector);
        proxyAsTimelock.executeUpgrade();
    }

    // --- GetImplementation Tests ---

    /// @notice Returns correct implementation address from proxy
    function test_GetImplementation_ReturnsCorrectAddress() public view {
        address currentImpl = proxyAsTimelock.getImplementation();
        assertEq(
            currentImpl,
            address(implementation),
            "getImplementation should return current implementation address"
        );
    }

    // --- Invalid Calldata Tests ---

    /// @notice Reverts if scheduled operation has invalid calldata length
    function test_RevertIf_ExecuteUpgrade_InvalidCalldataLength() public {
        // Manually schedule an operation with invalid (too short) calldata
        bytes memory invalidData = hex"12345678"; // Only 4 bytes, needs at least 100
        uint256 executionTime = block.timestamp + DELAY + 1;

        // Schedule the invalid operation directly via timelock helper
        bytes32 opHash = proxyAsTimelock.scheduleOperationForTest(
            address(proxyAsTimelock),
            invalidData,
            executionTime
        );

        // Manually set the operationId in storage
        vm.store(
            address(proxyAsTimelock),
            UUPS_TIMELOCK_UPGRADEABLE_CORE_STORAGE_SLOT,
            opHash
        );

        // Fast forward past delay
        vm.warp(executionTime + 1);

        // Should revert with InvalidUpgradeCalldata
        vm.expectRevert(UUPSTimelockUpgradeableCore.InvalidUpgradeCalldata.selector);
        proxyAsTimelock.executeUpgrade();
    }

    /// @notice Reverts if cancel is called with invalid calldata length
    function test_RevertIf_CancelUpgrade_InvalidCalldataLength() public {
        // Manually schedule an operation with invalid (too short) calldata
        bytes memory invalidData = hex"12345678"; // Only 4 bytes
        uint256 executionTime = block.timestamp + DELAY + 1;

        // Schedule the invalid operation directly via timelock helper
        bytes32 opHash = proxyAsTimelock.scheduleOperationForTest(
            address(proxyAsTimelock),
            invalidData,
            executionTime
        );

        // Manually set the operationId in storage
        vm.store(
            address(proxyAsTimelock),
            UUPS_TIMELOCK_UPGRADEABLE_CORE_STORAGE_SLOT,
            opHash
        );

        // Should revert with InvalidUpgradeCalldata when trying to cancel
        vm.expectRevert(UUPSTimelockUpgradeableCore.InvalidUpgradeCalldata.selector);
        proxyAsTimelock.cancelUpgrade();
    }

    /// @notice Test execute with initData to ensure decoding works correctly
    function test_ExecuteUpgrade_WithInitData() public {
        // Use valid init data
        bytes memory validInit = abi.encodeWithSignature('initialize(uint256)', DELAY * 2);

        _scheduleUpgrade(address(newImplementation), validInit);
        _warpToAfterDelay();
        proxyAsTimelock.executeUpgrade();

        // Verify upgrade succeeded
        address currentImpl = proxyAsTimelock.getImplementation();
        assertEq(
            currentImpl,
            address(newImplementation),
            "Implementation should be updated"
        );
    }

    /// @notice Test cancel with non-standard length data
    function test_CancelUpgrade_WithNonStandardLengthData() public {
        bytes memory nonStandardInit = new bytes(37); // 37 bytes
        for (uint256 i = 0; i < 37; i++) {
            nonStandardInit[i] = bytes1(uint8(i + 100));
        }

        _scheduleUpgrade(address(newImplementation), nonStandardInit);
        proxyAsTimelock.cancelUpgrade();

        // Verify no upgrade is scheduled
        bytes32 opHash = vm.load(
            address(proxyAsTimelock),
            UUPS_TIMELOCK_UPGRADEABLE_CORE_STORAGE_SLOT
        );
        assertEq(opHash, bytes32(0), "OperationId should be cleared");
    }
}
