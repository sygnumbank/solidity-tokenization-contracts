// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {StorageLayout} from "./storage/StorageLayout.sol";
import {PermissionManagerView} from "libs/PermissionManager/PermissionManagerView.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title RolesManager
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Manages roles and permissions for the SygFactory with restricted permission management
 */
contract RolesManager is StorageLayout, PermissionManagerView {
    /* ======== CONSTANTS ======== */

    // Empty group array size used when checking if caller is a token contract
    uint16 private constant ONE_ELEMENT_SIZE = 1;

    /* ======== ERRORS ======== */

    error InvalidGroupId();

    /* ======== ROLE CHECK FUNCTIONS ======== */

    /**
     * @notice Checks if an account has platform admin role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against (empty array if called from token)
     * @return True if the account is whitelisted for platform admin role in at least one of the
     *         specified groups and not blacklisted for the same role in any of them
     */
    function isPlatformAdmin(address _account, uint16[] memory _groupIds) public view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return doesUserHaveRole(_effectiveGroupIds, _account, uint8(Role.PLATFORM_ADMIN));
    }

    /**
     * @notice Checks if an account has role manager role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against (empty array if called from token)
     * @return True if the account is whitelisted for role manager role in at least one of the
     *         specified groups AND not blacklisted for the same role in any group (blacklist supersedes whitelist)
     */
    function isRoleManager(address _account, uint16[] memory _groupIds) public view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return doesUserHaveRole(_effectiveGroupIds, _account, uint8(Role.ROLE_MANAGER));
    }

    /**
     * @notice Checks if an account has operator role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against (empty array if called from token)
     * @return True if the account is whitelisted for operator role in at least one of the
     *         specified groups AND not blacklisted for the same role in any group (blacklist supersedes whitelist)
     */
    function isOperator(address _account, uint16[] memory _groupIds) public view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return doesUserHaveRole(_effectiveGroupIds, _account, uint8(Role.OPERATOR));
    }

    /**
     * @notice Checks if an account has system role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against (empty array if called from token)
     * @return True if the account is whitelisted for system role in at least one of the
     *         specified groups AND not blacklisted for the same role in any group (blacklist supersedes whitelist)
     */
    function isSystem(address _account, uint16[] memory _groupIds) public view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return doesUserHaveRole(_effectiveGroupIds, _account, uint8(Role.SYSTEM));
    }

    /**
     * @notice Checks if an account has pauser role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against (empty array if called from token)
     * @return True if the account is whitelisted for pauser role in at least one of the
     *         specified groups AND not blacklisted for the same role in any group (blacklist supersedes whitelist)
     */
    function isPauser(address _account, uint16[] memory _groupIds) public view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return doesUserHaveRole(_effectiveGroupIds, _account, uint8(Role.PAUSER));
    }

    /**
     * @notice Checks if an account has minter/burner role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against (empty array if called from token)
     * @return True if the account is whitelisted for minter/burner role in at least one of the
     *         specified groups AND not blacklisted for the same role in any group (blacklist supersedes whitelist)
     */
    function isMinterBurner(address _account, uint16[] memory _groupIds) public view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return doesUserHaveRole(_effectiveGroupIds, _account, uint8(Role.MINTER_BURNER));
    }

    /**
     * @notice Checks if an account has token user manager role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against (empty array if called from token)
     * @return True if the account is whitelisted for token user manager role in at least one of
     *         the specified groups AND not blacklisted for the same role in any group (blacklist supersedes whitelist)
     */
    function isTokenUserManager(address _account, uint16[] memory _groupIds) public view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return doesUserHaveRole(_effectiveGroupIds, _account, uint8(Role.TOKEN_USER_MANAGER));
    }

    /**
     * @notice Checks if an account has token role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against (empty array if called from token)
     * @return True if the account is whitelisted for token role in at least one of the
     *         specified groups AND not blacklisted for the same role in any group (blacklist supersedes whitelist)
     */
    function isToken(address _account, uint16[] memory _groupIds) public view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return doesUserHaveRole(_effectiveGroupIds, _account, uint8(Role.TOKEN));
    }

    /**
     * @notice Checks if an account has token user role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against (empty array if called from token)
     * @return True if the account is whitelisted for token user role in at least one of the
     *         specified groups AND not blacklisted for the same role in any group (blacklist supersedes whitelist)
     */
    function isTokenUser(address _account, uint16[] memory _groupIds) public view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return doesUserHaveRole(_effectiveGroupIds, _account, uint8(Role.TOKEN_USER));
    }

    /* ======== EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Updates platform admin role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _platformAdmin Whether to grant (true) or revoke (false) platform admin role
     */
    function updatePlatformAdmin(uint16 _groupId, address _account, bool _platformAdmin) external requiresAuth {
        if (_platformAdmin) {
            _addUserRole(_groupId, _account, uint8(Role.PLATFORM_ADMIN));
        } else {
            _resetUserRole(_groupId, _account, uint8(Role.PLATFORM_ADMIN));
        }
    }

    /**
     * @notice Updates role manager role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _roleManager Whether to grant (true) or revoke (false) role manager role
     */
    function updateRoleManager(uint16 _groupId, address _account, bool _roleManager) external requiresAuth {
        if (_roleManager) {
            _addUserRole(_groupId, _account, uint8(Role.ROLE_MANAGER));
        } else {
            _resetUserRole(_groupId, _account, uint8(Role.ROLE_MANAGER));
        }
    }

    /**
     * @notice Updates operator role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _operator Whether to grant (true) or revoke (false) operator role
     */
    function updateOperator(uint16 _groupId, address _account, bool _operator) external requiresAuth {
        if (_operator) {
            _addUserRole(_groupId, _account, uint8(Role.OPERATOR));
        } else {
            _resetUserRole(_groupId, _account, uint8(Role.OPERATOR));
        }
    }

    /**
     * @notice Updates system role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _system Whether to grant (true) or revoke (false) system role
     */
    function updateSystem(uint16 _groupId, address _account, bool _system) external requiresAuth {
        if (_system) {
            _addUserRole(_groupId, _account, uint8(Role.SYSTEM));
        } else {
            _resetUserRole(_groupId, _account, uint8(Role.SYSTEM));
        }
    }

    /**
     * @notice Updates pauser role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _pauser Whether to grant (true) or revoke (false) pauser role
     */
    function updatePauser(uint16 _groupId, address _account, bool _pauser) external requiresAuth {
        if (_pauser) {
            _addUserRole(_groupId, _account, uint8(Role.PAUSER));
        } else {
            _resetUserRole(_groupId, _account, uint8(Role.PAUSER));
        }
    }

    /**
     * @notice Updates minter/burner role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _minterBurner Whether to grant (true) or revoke (false) minter/burner role
     */
    function updateMinterBurner(uint16 _groupId, address _account, bool _minterBurner) external requiresAuth {
        if (isToken(msg.sender, new uint16[](ONE_ELEMENT_SIZE))) {
            if (tokenInfoMap[msg.sender].customGroupId != 0) {
                _groupId = tokenInfoMap[msg.sender].customGroupId;
            }
        }

        if (_groupId == 0) revert InvalidGroupId();

        if (_minterBurner) {
            _addUserRole(_groupId, _account, uint8(Role.MINTER_BURNER));
        } else {
            _resetUserRole(_groupId, _account, uint8(Role.MINTER_BURNER));
        }
    }

    /**
     * @notice Updates token user manager role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _tokenUserManager Whether to grant (true) or revoke (false) token user manager role
     */
    function updateTokenUserManager(uint16 _groupId, address _account, bool _tokenUserManager) external requiresAuth {
        if (isToken(msg.sender, new uint16[](ONE_ELEMENT_SIZE))) {
            if (tokenInfoMap[msg.sender].customGroupId != 0) {
                _groupId = tokenInfoMap[msg.sender].customGroupId;
            }
        }

        if (_groupId == 0) revert InvalidGroupId();

        if (_tokenUserManager) {
            _addUserRole(_groupId, _account, uint8(Role.TOKEN_USER_MANAGER));
        } else {
            _resetUserRole(_groupId, _account, uint8(Role.TOKEN_USER_MANAGER));
        }
    }

    /**
     * @notice Updates token user role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _tokenUser Whether to grant (true) or revoke (false) token user role
     */
    function updateTokenUser(uint16 _groupId, address _account, bool _tokenUser) external requiresAuth {
        if (isToken(msg.sender, new uint16[](ONE_ELEMENT_SIZE))) {
            if (tokenInfoMap[msg.sender].customGroupId != 0) {
                _groupId = tokenInfoMap[msg.sender].customGroupId;
            }
        }

        if (_groupId == 0) revert InvalidGroupId();

        if (_tokenUser) {
            _addUserRole(_groupId, _account, uint8(Role.TOKEN_USER));
        } else {
            _resetUserRole(_groupId, _account, uint8(Role.TOKEN_USER));
        }
    }

    /**
     * @notice Blacklist a user from the token user role within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to blacklist / unblacklist
     * @param _blacklistTokenUser Whether to blacklist (true) or revoke the blacklist (false)
     */
    function blacklistTokenUser(uint16 _groupId, address _account, bool _blacklistTokenUser) external requiresAuth {
        if (isToken(msg.sender, new uint16[](ONE_ELEMENT_SIZE))) {
            if (tokenInfoMap[msg.sender].customGroupId != 0) {
                _groupId = tokenInfoMap[msg.sender].customGroupId;
            }
        }

        if (_groupId == 0) revert InvalidGroupId();

        if (_blacklistTokenUser) {
            _blacklistUserRole(_groupId, _account, uint8(Role.TOKEN_USER));
        } else {
            _resetUserRole(_groupId, _account, uint8(Role.TOKEN_USER));
        }
    }
}