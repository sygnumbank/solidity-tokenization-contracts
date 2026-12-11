// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {UUPSUpgradeableCore} from './UUPSUpgradeableCore.sol';
import {Timelock} from 'libs/Timelock/Timelock.sol';
import {BytesLib} from 'libs/utils/bytes/BytesLib.sol';

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title UUPSTimelockUpgradeableCore
 * @author Sygnum
 * @notice Core implementation that combines UUPS upgradeability with Timelock functionality for secure, delayed upgrades.
 *         Contains only internal functions for use by derived contracts.
 *         Enables governance mechanisms where upgrades are executed only after a specified delay,
 *         providing a safety window for stakeholders.
 *         Inherits from both `UUPSUpgradeableCore` for upgradeability and `Timelock` for delayed execution.
 */
abstract contract UUPSTimelockUpgradeableCore is UUPSUpgradeableCore, Timelock {
    using BytesLib for bytes;

    /* ======== Custom Errors ======== */
    error AlreadyUpgrading();
    error NoUpgradeScheduled();
    error UnAuthorizedCall();
    error InvalidDelay();
    error InvalidUpgradeCalldata();

    event Callers(address indexed caller, address indexed context);

    /* ======== State Variables ======== */
    /**
     * @dev Storage slot for tracking the upgrade operation state.
     *      Prevents re-entrancy during the upgrade process.
     *      keccak256(abi.encode(uint256(keccak256("UUPSTimelockUpgradeableCore.TimelockUpgradeableStorage")) - 1)) & ~bytes32(uint256(0xff))
     */
    bytes32 private constant UUPS_TIMELOCK_UPGRADEABLE_CORE_STORAGE_SLOT =
        0x2c9356b94ada349e65b0a691cd15e24beddfc13e05a26de25d9c64509c824400;

    /// @custom:storage-location erc7201:UUPSTimelockUpgradeableCore.TimelockUpgradeableStorage
    struct TimelockUpgradeableStorage {
        /// @notice The hash of the currently scheduled upgrade operation, or zero if none.
        bytes32 operationId;
        /// @notice The delay in seconds before a queued operation can be executed.
        uint256 delay;
    }

    /* ======== Modifiers ======== */

    /// @notice Ensures the contract is not currently upgrading.
    modifier isNotUpgrading() {
        if (_isUpgrading()) {
            revert AlreadyUpgrading();
        }
        _;
    }

    /// @notice Ensures the contract is currently upgrading.
    modifier isUpgrading() {
        if (!_isUpgrading()) {
            revert NoUpgradeScheduled();
        }
        _;
    }

    /// @notice Restricts function to internal calls only.
    modifier isInternalCall() {
        emit Callers(msg.sender, address(this));
        if (msg.sender != address(this)) revert UnAuthorizedCall();
        _;
    }

    /* ======== Internal Initializer ======== */

    /**
     * @notice Initializes the UUPSTimelock with a specified delay.
     * @dev Idempotent: Only initializes if delay is not already set (default value is 0).
     *      This preserves existing delay during upgrades - new init data will not override existing delay.
     * @param _delay The delay in seconds before a queued operation can be executed.
     */
    function _UUPSTimelock_init(uint256 _delay) internal {
        TimelockUpgradeableStorage storage $ = _getTimelockUpgradeableStorage();
        if ($.delay == 0) {
            _setDelay(_delay);
        }
    }

    /* ======== Internal State-Changing Functions ======== */

    /**
     * @notice Executes the scheduled upgrade operation after the timelock delay has elapsed.
     * @dev Finalizes the upgrade by executing the operation previously scheduled via `queueUpgrade`.
     *      Checks that the upgrade is authorized and the timelock conditions are met before proceeding.
     *      Decodes the scheduled calldata to extract the new implementation address and initialization data,
     *      then invokes _authorizeUpgrade before executing the operation.
     *      Upon successful execution, the upgrade operation is cleared from storage.
     * @custom:reverts NoUpgradeScheduled if there is no upgrade operation in progress.
     * @custom:reverts TimelockDoesNotExist if the scheduled operation does not exist.
     * @custom:reverts TimelockNotReached if the timelock delay has not yet elapsed.
     * @custom:reverts InvalidUpgradeCalldata if the scheduled calldata is invalid.
     */
    function _executeUpgrade() internal {
        TimelockUpgradeableStorage storage $ = _getTimelockUpgradeableStorage();
        bytes32 _operationId = $.operationId;
        (, bytes memory _data, , ) = getScheduledOperationDetails(_operationId);

        // Decode the scheduled calldata to extract newImplementation and initData
        (address _newImplementation, bytes memory _initData) = _decodeUpgradeCalldata(_data);

        // Authorize the upgrade with the correct parameters
        _authorizeUpgrade(_newImplementation, _initData);

        _executeScheduledOperation(_operationId);
        delete $.operationId;
    }

    /**
     * @notice Cancels a scheduled upgrade operation.
     * @dev Allows cancellation of a previously scheduled upgrade operation at any time before it is finalized.
     *      Decodes the scheduled calldata to extract the new implementation address and initialization data,
     *      then invokes _authorizeUpgrade before canceling the operation.
     *      Removes the scheduled operation from storage, preventing it from being executed in the future.
     *      If no upgrade is currently scheduled, this function has no effect.
     * @custom:emits Canceled(bytes32 operationId) when the operation is successfully canceled.
     * @custom:reverts InvalidUpgradeCalldata if the scheduled calldata is invalid.
     */
    function _cancelUpgrade() internal {
        TimelockUpgradeableStorage storage $ = _getTimelockUpgradeableStorage();
        bytes32 _operationId = $.operationId;
        (, bytes memory _data, , ) = getScheduledOperationDetails(_operationId);

        // Decode the scheduled calldata to extract newImplementation and initData
        (address _newImplementation, bytes memory _initData) = _decodeUpgradeCalldata(_data);

        // Authorize the upgrade cancellation with the correct parameters
        _authorizeUpgrade(_newImplementation, _initData);

        _cancelScheduledOperation(_operationId);
        delete $.operationId;
    }

    /**
     * @notice Executes the upgrade to a new implementation with optional initialization data.
     * @dev Intended to be called internally by the contract itself as part of the timelock upgrade flow.
     *      Performs the upgrade to the specified implementation and optionally executes additional setup logic.
     *      Access is restricted to internal calls only via the `isInternalCall` modifier.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data Optional initialization calldata to execute on the new implementation after the upgrade.
     */
    function _callUpgradeToAndCallUUPS(
        address _newImplementation,
        bytes memory _data
    ) internal isInternalCall {
        _upgradeToAndCallUUPS(_newImplementation, _data);
    }

    /**
     * @notice Schedules the upgrade operation with the timelock.
     * This is a overrideable function to be overridden by derived contracts to implement custom validations.
     * @dev Schedules the upgrade operation to be executed after the timelock delay.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data The data to be passed to the `callUpgradeToAndCallUUPS` function.
     */
    function _triggerUpgrade(
        address _newImplementation,
        bytes memory _data
    ) internal virtual override {
        _scheduleUpgrade(_newImplementation, _data);
    }

    /**
     * @notice Schedules the upgrade operation with the timelock.
     * @dev Encodes the upgrade operation and schedules it for execution after the delay.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data The data to be passed to the `callUpgradeToAndCallUUPS` function.
     */
    function _scheduleUpgrade(
        address _newImplementation,
        bytes memory _data
    ) internal isNotUpgrading {
        TimelockUpgradeableStorage storage $ = _getTimelockUpgradeableStorage();
        // Add the delay to the current block timestamp to get the scheduled execution time ahead of the current block.
        // solhint-disable-next-line not-rely-on-time
        uint256 _executionTimestamp = block.timestamp + $.delay;

        bytes32 _operationId = _scheduleOperation(
            address(this),
            abi.encodeWithSignature(
                "callUpgradeToAndCallUUPS(address,bytes)",
                _newImplementation,
                _data
            ),
            _executionTimestamp
        );

        $.operationId = _operationId;
    }

    /* ======== Private State-Changing Functions ======== */

    /**
     * @notice Sets the delay for the timelock.
     * @dev Sets the delay in seconds before a queued operation can be executed.
     * @param _delay The delay in seconds.
     */
    function _setDelay(uint256 _delay) private {
        if (_delay == 0) revert InvalidDelay();
        TimelockUpgradeableStorage storage $ = _getTimelockUpgradeableStorage();
        $.delay = _delay;
    }

    /* ======== Private View/Pure Functions ======== */

    /**
     * @notice Decodes and validates scheduled upgrade calldata.
     * @dev Extracts the new implementation address and initialization data from the scheduled operation calldata.
     *      Validates that the function selector matches `callUpgradeToAndCallUUPS(address,bytes)`.
     * @param _data The encoded calldata from the scheduled operation.
     * @return _newImplementation The address of the new implementation contract.
     * @return _initData The initialization calldata to be executed on the new implementation.
     * @custom:reverts InvalidUpgradeCalldata if the function selector does not match or decoding fails.
     */
    function _decodeUpgradeCalldata(
        bytes memory _data
    ) private pure returns (address _newImplementation, bytes memory _initData) {
        // Validate minimum length for callUpgradeToAndCallUUPS(address,bytes):
        // - 4 bytes:  function selector
        // - 32 bytes: address parameter (newImplementation)
        // - 32 bytes: offset to dynamic bytes data (required by ABI encoding, points to byte 64)
        // - 32 bytes: length of bytes array (can be 0 for empty initData)
        // Total: 100 bytes minimum (data itself can be empty)
        if (_data.length < 100) {
            revert InvalidUpgradeCalldata();
        }

        // Decode the parameters
        // Skip the first 4 bytes (selector) and decode (address, bytes)
        (_newImplementation, _initData) = abi.decode(
            _data.slice(4, _data.length),
            (address, bytes)
        );
    }

    /**
     * @notice Checks if the contract is currently in the upgrading state.
     * @return value `true` if the contract is upgrading, `false` otherwise.
     */
    function _isUpgrading() private view returns (bool) {
        TimelockUpgradeableStorage storage $ = _getTimelockUpgradeableStorage();
        return $.operationId != bytes32(0);
    }

    /**
     * @dev Returns the TimelockUpgradeableStorage struct.
     */
    function _getTimelockUpgradeableStorage()
        private
        pure
        returns (TimelockUpgradeableStorage storage $)
    {
        // Use assembly to simply slot the storage location into a variable
        // solhint-disable-next-line no-inline-assembly
        assembly {
            $.slot := UUPS_TIMELOCK_UPGRADEABLE_CORE_STORAGE_SLOT
        }
    }
}
