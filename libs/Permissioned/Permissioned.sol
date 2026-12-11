// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {PermissionedView} from "libs/Permissioned/PermissionedView.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title Permissioned
 * @notice Standard Permissioned implementation that extends PermissionedView
 * and exposes the public interface functions.
 * @dev Contracts inheriting from this will be able to perform role-based access control checks
 * using the requiresAuth modifier
 */
abstract contract Permissioned is PermissionedView {
    /* ========== EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS ========== */

    /**
     * @notice Sets the permission manager address
     * @param _permissionManagerAddress The new permission manager address
     */
    function setPermissionManagerAddress(address _permissionManagerAddress) public requiresAuth {
        _setPermissionManagerAddress(_permissionManagerAddress);
    }
}
