// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "./IUUPSSynchronousUpgradeable.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title IUUPSAsynchronousUpgradeable
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Interface for asynchronous UUPS upgrades with timelock delay
 * @dev Contracts implementing this interface perform upgrades asynchronously,
 *      meaning the upgrade is scheduled when upgradeToAndCall is called and must be
 *      executed later via executeUpgrade after the timelock delay has elapsed.
 *      This provides a safety window for stakeholders to review pending upgrades.
 */
interface IUUPSAsynchronousUpgradeable is IUUPSSynchronousUpgradeable {
    /**
     * @notice Executes a previously scheduled upgrade after the timelock delay
     * @dev Can only be called after the timelock delay has elapsed since scheduling
     */
    function executeUpgrade() external;

    /**
     * @notice Cancels a scheduled upgrade operation
     * @dev Removes the scheduled upgrade before it is executed
     */
    function cancelUpgrade() external;
}
