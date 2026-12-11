// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {UUPSTimelockUpgradeableView} from './UUPSTimelockUpgradeableView.sol';

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title UUPSTimelockUpgradeable
 * @author Sygnum
 * @notice Standard UUPS Timelock implementation that extends UUPSTimelockUpgradeableView
 *         and exposes the public interface functions.
 *         Combines UUPS upgradeability with Timelock functionality for secure, delayed upgrades.
 *         Enables governance mechanisms where upgrades are executed only after a specified delay,
 *         providing a safety window for stakeholders.
 */
abstract contract UUPSTimelockUpgradeable is UUPSTimelockUpgradeableView {

    /* ======== External/Public State-Changing Functions ======== */

    /**
     * @notice Upgrades the implementation and optionally executes a function call.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data Optional memory to execute after the upgrade.
     */
    function upgradeToAndCall(
        address _newImplementation,
        bytes memory _data
    ) public onlyProxy {
        _upgradeToAndCall(_newImplementation, _data);
    }

    /**
     * @notice Executes the scheduled upgrade operation after the timelock delay has elapsed.
     * @dev Finalizes the upgrade by executing the operation previously scheduled via `queueUpgrade`.
     *      Checks that the upgrade is authorized and the timelock conditions are met before proceeding.
     *      Upon successful execution, the upgrade operation is cleared from storage.
     * @custom:reverts NoUpgradeScheduled if there is no upgrade operation in progress.
     * @custom:reverts TimelockDoesNotExist if the scheduled operation does not exist.
     * @custom:reverts TimelockNotReached if the timelock delay has not yet elapsed.
     */
    function executeUpgrade() public isUpgrading {
        _executeUpgrade();
    }

    /**
     * @notice Cancels a scheduled upgrade operation.
     * @dev Allows cancellation of a previously scheduled upgrade operation at any time before it is finalized.
     *      Removes the scheduled operation from storage, preventing it from being executed in the future.
     *      If no upgrade is currently scheduled, this function has no effect.
     * @custom:emits Canceled(bytes32 operationId) when the operation is successfully canceled.
     */
    function cancelUpgrade() public isUpgrading {
        _cancelUpgrade();
    }

    /**
     * @notice Executes the upgrade to a new implementation with optional initialization data.
     * @dev Intended to be called internally by the contract itself as part of the timelock upgrade flow.
     *      Performs the upgrade to the specified implementation and optionally executes additional setup logic.
     *      Access control is enforced within the internal _callUpgradeToAndCallUUPS function via the `isInternalCall` modifier.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data Optional initialization calldata to execute on the new implementation after the upgrade.
     */
    function callUpgradeToAndCallUUPS(
        address _newImplementation,
        bytes memory _data
    ) public {
        _callUpgradeToAndCallUUPS(_newImplementation, _data);
    }
}
