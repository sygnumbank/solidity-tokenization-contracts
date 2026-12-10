// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {PermissionManagerCore} from "libs/PermissionManager/PermissionManagerCore.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title PermissionManagerView
 * @author SYGNUM AG - Blockchain team 3301
 * @notice View-only PermissionManager implementation that exposes only essential view functions
 * @dev This contract provides read-only access to the permission management system without
 *      state-changing functions. It's designed for contracts that need to query permissions
 *      but should not modify them directly.
 */
abstract contract PermissionManagerView is PermissionManagerCore {
    /*//////////////////////////////////////////////////////////////
                        EXTERNAL/PUBLIC VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns the role bitmap for a user in a specific group
     * @param _group The group identifier to check
     * @param _user The address of the user to check
     * @return The role bitmap of the user in the group
     */
    function getUserRolesInGroup(uint16 _group, address _user) public view returns (bytes32) {
        return _getUserRolesInGroup(_group, _user);
    }

    /**
     * @notice Checks if a user has effective permission for a role across multiple groups (whitelisted and not blacklisted)
     * @param _groups Array of group identifiers to check
     * @param _user The address of the user to check
     * @param _role The role identifier to check (0-127)
     * @return Boolean indicating whether the user is whitelisted for the role in at least one of
     *         the groups and not blacklisted for the same role in any of them
     */
    function doesUserHaveRole(uint16[] memory _groups, address _user, uint8 _role) public view returns (bool) {
        return _doesUserHaveRole(_groups, _user, _role);
    }

    /**
     * @notice Returns whether a function is public
     * @param _functionSig The function signature to check
     * @return Whether the function is public
     */
    function isPublicFunction(bytes4 _functionSig) public view returns (bool) {
        return _isPublicFunction(_functionSig);
    }

    /**
     * @notice Checks if a user can call a specific function
     * @dev Automatically loads applicable permission groups based on context (msg.sender)
     * @param _user The address of the user to check permissions for
     * @param _functionSig The 4-byte function signature to check permissions for
     * @return Boolean indicating whether the user can call the function
     */
    function canCall(address _user, bytes4 _functionSig) public view returns (bool) {
        uint16[] memory _groups = _loadApplicablePermissionGroups(_user, _functionSig, msg.sender);
        return _canCall(_user, _functionSig, _groups);
    }
}
