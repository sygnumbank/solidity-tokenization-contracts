// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {PausableCore} from "libs/Pausable/PausableCore.sol";
import {PermissionedCore} from "libs/Permissioned/PermissionedCore.sol";
import {IPausable} from "libs/Pausable/interfaces/IPausable.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title PausableSygToken
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Pausable contract with role-based access control for pause/unpause operations
 * @dev This contract extends PausableCore to add authorization checks for pause/unpause operations.
 *      Only accounts with appropriate permissions can pause or unpause the contract.
 */
abstract contract PausableSygToken is PausableCore, PermissionedCore, IPausable {
    /* ======== EXTERNAL/PUBLIC VIEW FUNCTIONS ======== */

    /**
     * @notice Returns whether the contract is paused
     * @return Boolean True if the contract is paused, false otherwise
     */
    function isPaused() public view returns (bool) {
        return _isPaused();
    }

    /* ======== EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Pauses the contract
     * @dev Requires pauser authorization to execute
     */
    function pause() external requiresAuth {
        _pause();
    }

    /**
     * @notice Unpauses the contract
     * @dev Requires pauser authorization to execute
     */
    function unpause() external requiresAuth {
        _unpause();
    }
}
