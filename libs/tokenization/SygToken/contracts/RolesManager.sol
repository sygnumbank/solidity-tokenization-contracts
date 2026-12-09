// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {PausableCore} from "libs/Pausable/PausableCore.sol";
import {Permissioned} from "libs/Permissioned/Permissioned.sol";
import {ISygFactory} from "apps/tokenization/SygFactory/interfaces/ISygFactory.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title RolesManager
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Manages role checking and user management by delegating to SygFactory
 * @dev This contract provides role-based access control functions that delegate to the permission manager (SygFactory).
 *      SygFactory automatically determines the applicable groups based on msg.sender (this token contract).
 */
abstract contract RolesManager is PausableCore, Permissioned {
    /* ======== EVENTS ======== */

    event MinterBurnerUpdated(address indexed account, bool minterBurner);
    event TokenUserManagerUpdated(address indexed account, bool tokenUserManager);
    event TokenUserUpdated(address indexed account, bool tokenUser);
    event TokenUserBlacklisted(address indexed account, bool blacklist);

    /* ======== EXTERNAL/PUBLIC VIEW/PURE FUNCTIONS ======== */

    /**
     * @notice Checks if an account is a role manager
     * @dev Groups are automatically determined by SygFactory based on this token's address.
     *      Returns true only if the account is whitelisted in at least one group AND not blacklisted
     *      in any group (blacklist supersedes whitelist).
     * @param _account The account address to check
     * @return True if the account is a role manager
     */
    function isRoleManager(address _account) external view returns (bool) {
        return ISygFactory(getPermissionManagerAddress()).isRoleManager(_account, new uint16[](0));
    }

    /**
     * @notice Checks if an account is an operator
     * @dev Groups are automatically determined by SygFactory based on this token's address.
     *      Returns true only if the account is whitelisted in at least one group AND not blacklisted
     *      in any group (blacklist supersedes whitelist).
     * @param _account The account address to check
     * @return True if the account is an operator
     */
    function isOperator(address _account) external view returns (bool) {
        return ISygFactory(getPermissionManagerAddress()).isOperator(_account, new uint16[](0));
    }

    /**
     * @notice Checks if an account is a system account
     * @dev Groups are automatically determined by SygFactory based on this token's address.
     *      Returns true only if the account is whitelisted in at least one group AND not blacklisted
     *      in any group (blacklist supersedes whitelist).
     * @param _account The account address to check
     * @return True if the account is a system account
     */
    function isSystem(address _account) external view returns (bool) {
        return ISygFactory(getPermissionManagerAddress()).isSystem(_account, new uint16[](0));
    }

    /**
     * @notice Checks if an account is a pauser
     * @dev Groups are automatically determined by SygFactory based on this token's address.
     *      Returns true only if the account is whitelisted in at least one group AND not blacklisted
     *      in any group (blacklist supersedes whitelist).
     * @param _account The account address to check
     * @return True if the account is a pauser
     */
    function isPauser(address _account) external view returns (bool) {
        return ISygFactory(getPermissionManagerAddress()).isPauser(_account, new uint16[](0));
    }

    /**
     * @notice Checks if an account is a minter/burner
     * @dev Groups are automatically determined by SygFactory based on this token's address.
     *      Returns true only if the account is whitelisted in at least one group AND not blacklisted
     *      in any group (blacklist supersedes whitelist).
     * @param _account The account address to check
     * @return True if the account is a minter/burner
     */
    function isMinterBurner(address _account) external view returns (bool) {
        return ISygFactory(getPermissionManagerAddress()).isMinterBurner(_account, new uint16[](0));
    }

    /**
     * @notice Checks if an account is a token user manager
     * @dev Groups are automatically determined by SygFactory based on this token's address.
     *      Returns true only if the account is whitelisted in at least one group AND not blacklisted
     *      in any group (blacklist supersedes whitelist).
     * @param _account The account address to check
     * @return True if the account is a token user manager
     */
    function isTokenUserManager(address _account) external view returns (bool) {
        return ISygFactory(getPermissionManagerAddress()).isTokenUserManager(_account, new uint16[](0));
    }

    /**
     * @notice Checks if an account is a token user
     * @dev Groups are automatically determined by SygFactory based on this token's address.
     *      Returns true only if the account is whitelisted in at least one group AND not blacklisted
     *      in any group (blacklist supersedes whitelist).
     * @param _account The account address to check
     * @return True if the account is a token user
     */
    function isTokenUser(address _account) external view returns (bool) {
        return ISygFactory(getPermissionManagerAddress()).isTokenUser(_account, new uint16[](0));
    }

    /* ======== EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Updates the minter/burner status for a given account by calling SygFactory
     * @param _account The address of the account to update
     * @param _minterBurner True to give minter/burner role to the account, false to remove minter/burner role
     */
    function updateMinterBurner(address _account, bool _minterBurner) external requiresAuth whenNotPaused {
        ISygFactory(getPermissionManagerAddress()).updateMinterBurner(0, _account, _minterBurner);
        emit MinterBurnerUpdated(_account, _minterBurner);
    }

    /**
     * @notice Updates the token user manager status for a given account by calling SygFactory
     * @param _account The address of the account to update
     * @param _tokenUserManager True to give token user manager role to the account, false to remove token user manager role
     */
    function updateTokenUserManager(address _account, bool _tokenUserManager) external requiresAuth whenNotPaused {
        ISygFactory(getPermissionManagerAddress()).updateTokenUserManager(0, _account, _tokenUserManager);
        emit TokenUserManagerUpdated(_account, _tokenUserManager);
    }

    /**
     * @notice Updates the token user status for a given account by calling SygFactory
     * @dev Requires custom group ID to be enabled (customGroupId != 0)
     * @param _account The address of the account to update
     * @param _tokenUser True to give token user role to the account, false to remove token user role
     */
    function updateTokenUser(address _account, bool _tokenUser) external requiresAuth whenNotPaused {
        ISygFactory(getPermissionManagerAddress()).updateTokenUser(0, _account, _tokenUser);
        emit TokenUserUpdated(_account, _tokenUser);
    }

    /**
     * @notice Blacklist a user from the token user role for a given account by calling SygFactory
     * @dev Requires custom group ID to be enabled (customGroupId != 0)
     * @param _account The address of the account to update
     * @param _blacklist True to blacklist the user from the token user role, false to unblacklist the user from the token user role
     */
    function blacklistTokenUser(address _account, bool _blacklist) external requiresAuth whenNotPaused {
        ISygFactory(getPermissionManagerAddress()).blacklistTokenUser(0, _account, _blacklist);
        emit TokenUserBlacklisted(_account, _blacklist);
    }
}
