// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {PermissionManagerView} from "libs/PermissionManager/PermissionManagerView.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title PermissionManager
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Standard PermissionManager implementation that extends PermissionManagerView
 * and exposes the permission management interface functions with group-based role management.
 */
contract PermissionManager is PermissionManagerView {

    /*//////////////////////////////////////////////////////////////
                        EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Sets a function to be publicly accessible
     * @dev Initial setup for public permission. Must not be already registered.
     * @param _functionSig The 4-byte function signature to configure
     */
    function setPublicPermission(bytes4 _functionSig) public requiresAuth {
        _setPublicPermission(_functionSig);
    }

    /**
     * @notice Updates public permission for an already registered function
     * @dev Can only update registered functions.
     * @param _functionSig The 4-byte function signature to update
     * @param _enabled Whether the function should be publicly accessible (true) or restricted (false)
     */
    function updatePublicPermission(bytes4 _functionSig, bool _enabled) public requiresAuth {
        _updatePublicPermission(_functionSig, _enabled);
    }

    /**
     * @notice Adds a user to a specific role in a group
     * @param _group The group identifier
     * @param _user The address of the user to add to role
     * @param _role The role identifier to add (0-127)
     */
    function addUserRole(uint16 _group, address _user, uint8 _role) public requiresAuth {
        _addUserRole(_group, _user, _role);
    }

    /**
     * @notice Blacklists a user for a specific role in a group
     * @param _group The group identifier
     * @param _user The address of the user to blacklist
     * @param _role The role identifier to blacklist (0-127)
     */
    function blacklistUserRole(uint16 _group, address _user, uint8 _role) public requiresAuth {
        _blacklistUserRole(_group, _user, _role);
    }

    /**
     * @notice Resets a user's role to an uninitialized state (00) in a group
     * @param _group The group identifier
     * @param _user The address of the user
     * @param _role The role identifier to reset (0-127)
     */
    function resetUserRole(uint16 _group, address _user, uint8 _role) public requiresAuth {
        _resetUserRole(_group, _user, _role);
    }

    /**
     * @notice Sets permissions for multiple roles to call a specific function
     * @dev Initial setup for role-based permissions. Must not be already registered.
     * @param _functionSig The 4-byte function selector to configure
     * @param _roleIds Array of role identifiers (0-127) that can call this function
     */
    function setRolesPermission(bytes4 _functionSig, uint8[] memory _roleIds) public requiresAuth {
        _setRolesPermission(_functionSig, _roleIds);
    }

    /**
     * @notice Updates permission for a single role to call a specific function
     * @dev Can only update registered functions.
     *      Adds role permission when enabled is true, removes when false.
     *      When adding role permissions, automatically disables public access.
     * @param _functionSig The 4-byte function selector to configure
     * @param _role The role identifier (0-127)
     * @param _enabled Whether to grant permission (true) or revoke permission (false)
     */
    function updateRolePermission(bytes4 _functionSig, uint8 _role, bool _enabled) public requiresAuth {
        _updateRolePermission(_functionSig, _role, _enabled);
    }

    /**
     * @notice Resets permissions for a specific function
     * @dev Clears both public and role-based permissions for the specified function.
     *      WARNING: This does NOT reset user role assignments, only function permissions.
     * @param _functionSig The 4-byte function selector to reset
     */
    function resetPermissions(bytes4 _functionSig) public requiresAuth {
        _resetPermissions(_functionSig);
    }

    /**
     * @notice Removes all roles from a user in a specific group
     * @param _group The group identifier
     * @param _user The address of the user whose roles should be reset
     */
    function resetUserRolesInGroup(uint16 _group, address _user) public requiresAuth {
        _resetUserRolesInGroup(_group, _user);
    }
}
