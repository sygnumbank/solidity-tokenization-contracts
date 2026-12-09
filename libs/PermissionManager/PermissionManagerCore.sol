// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title PermissionManagerCore
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Core permission management implementation with slot storage pattern
 * @dev This contract provides the core functionality for role-based permissions with group-based access control.
 *      It uses slot storage pattern to manage role-based permissions with group support.
 *      It provides a comprehensive system for:
 *      - Assigning roles to users within specific groups
 *      - Configuring function-level permissions for roles
 *      - Setting public permissions for specific functions
 *      - Managing user whitelist/blacklist status for roles
 *
 *      The group model allows for logical separation of users across different departments
 *      or organizations. Each user can have different role assignments in different groups,
 *      enabling fine-grained access control across organizational boundaries.
 *
 *      Contracts that inherit from PermissionManagerCore must implement any additional
 *      authorization logic specific to their use case while leveraging the base
 *      permission management system provided here.
 *
 *      The system supports up to 128 different roles (0-127) per group and maintains separate
 *      role assignments for each user in each group. Each role has both whitelist and blacklist
 *      bits, allowing for granular permission control. Public functions can be accessed by
 *      anyone, regardless of their role assignments.
 */
abstract contract PermissionManagerCore {
    /* ======== STATE VARIABLES ======== */
    
    /**
     * @dev PERMISSION_MANAGER_STORAGE_SLOT is a constant used to locate the PermissionManagerStorage struct in storage.
     * This ensures a unique storage slot, minimizing collision risks with other storage variables in the contract.
     * It's calculated as keccak256(abi.encode(uint256(keccak256("PermissionManagerCore.PermissionManagerStorage")) - 1)) & ~bytes32(uint256(0xff)).
     */
    bytes32 private constant PERMISSION_MANAGER_CORE_STORAGE_SLOT =
        0x31f703e9d9d60912870f8b3156da76d11cbd7f7db67e551ddf3ac9400fb05e00;

    /// @custom:storage-location erc7201:PermissionManagerCore.PermissionManagerStorage
    struct PermissionManagerStorage {
        mapping(uint16 groupId => mapping(address user => bytes32 roles)) getRolesOnGroup;
        mapping(bytes4 functionSig => bool isPublic) isPublicFunction;
        mapping(bytes4 functionSig => bytes32 roles) getFunctionRoles;
        mapping(bytes4 functionSig => bool isRegistered) isFunctionRegistered;
    }

    /* ========== CONSTANTS ========== */
    uint8 internal constant WHITELIST_BIT_OFFSET = 0;
    uint8 internal constant BLACKLIST_BIT_OFFSET = 1;
    uint8 internal constant BITS_PER_ROLE = 2;
    uint8 internal constant MAX_ROLES_PER_GROUP = 128;
    bytes32 internal constant WHITELIST_MASK = 0x5555555555555555555555555555555555555555555555555555555555555555; // ...010101 (right-to-left: whitelist bits at positions 0,2,4,... for roles 0,1,2,... e.g., 000001 = whitelisted role 0, 000100 = whitelisted role 1)
    bytes32 internal constant BLACKLIST_MASK = 0xAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA; // ...101010 (right-to-left: blacklist bits at positions 1,3,5,... for roles 0,1,2,... e.g., 000010 = blacklisted role 0, 001000 = blacklisted role 1)

    /* ========== EVENTS ========== */

    event UserRoleAdded(address indexed user, uint16 indexed group, uint8 indexed role);
    event UserRoleBlacklisted(address indexed user, uint16 indexed group, uint8 indexed role);
    event UserRoleReset(address indexed user, uint16 indexed group, uint8 indexed role);
    event UserRolesReset(address indexed user, uint16 indexed group);
    event FunctionRegistered(bytes4 indexed functionSig);
    event FunctionPermissionUpdated(bytes4 indexed functionSig, bool isPublic, bytes32 roles);
    event FunctionPermissionsReset(bytes4 indexed functionSig);

    /* ========== ERRORS ========== */

    error Unauthorized();
    error InvalidRoleId(uint8 expectedRole);
    error InvalidRole(address account, uint8 expectedRole);
    error GroupMismatch();
    error AddressAlreadyInGroup();
    error FunctionHasNoPermissions(bytes4 functionSig);
    error FunctionAlreadyRegistered(bytes4 functionSig);
    error FunctionNotRegistered(bytes4 functionSig);
    error FunctionHasRolePermissions(bytes4 functionSig);
    error EmptyRolesArray();

    /* ========== VIEW FUNCTIONS ========== */

    /**
     * @notice Returns the role bitmap for a user in a specific group
     * @param _group The group identifier to check
     * @param _user The address of the user to check
     * @return The role bitmap of the user in the group
     */
    function _getUserRolesInGroup(uint16 _group, address _user) internal view returns (bytes32) {
        PermissionManagerStorage storage $ = _getPermissionManagerStorage();
        return $.getRolesOnGroup[_group][_user];
    }

    /**
     * @notice Returns whether a function is public
     * @param _functionSig The function signature to check
     * @return Whether the function is public
     */
    function _isPublicFunction(bytes4 _functionSig) internal view returns (bool) {
        PermissionManagerStorage storage $ = _getPermissionManagerStorage();
        return $.isPublicFunction[_functionSig];
    }

    /**
     * @notice Returns the roles that can call a function
     * @param _functionSig The function signature to check
     * @return The role bitmap for the function
     */
    function _getFunctionRoles(bytes4 _functionSig) internal view returns (bytes32) {
        PermissionManagerStorage storage $ = _getPermissionManagerStorage();
        return $.getFunctionRoles[_functionSig];
    }

    /**
     * @notice Checks if a user is blacklisted for a specific role across multiple groups
     * @dev Uses bitwise operations to check the blacklist bit for the role in merged roles.
     *      Each role uses 2 bits: whitelist (even positions) and blacklist (odd positions).
     *      Example: For role 0, checks bit 1; for role 1, checks bit 3.
     *      Bit pattern examples (6 bits): 000010 = blacklisted role 0, 001000 = blacklisted role 1
     * @param _groups Array of group identifiers to check
     * @param _user The address of the user to check
     * @param _role The role identifier to check (0-127)
     * @return Boolean indicating whether the user is blacklisted for the role in any of the groups
     */
    function _isUserBlacklistedForRole(uint16[] memory _groups, address _user, uint8 _role) internal view returns (bool) {
        if (_role >= MAX_ROLES_PER_GROUP) revert InvalidRoleId(_role);

        bytes32 _mergedRoles = _getMergedUserRoles(_user, _groups);
        uint256 _bitPosition = _role * BITS_PER_ROLE + BLACKLIST_BIT_OFFSET;
        return (uint256(_mergedRoles) >> _bitPosition) & 1 != 0;
    }

    /**
     * @notice Checks if a user has effective permission for a role across multiple groups (whitelisted and not blacklisted)
     * @dev A user has effective permission if they are whitelisted and not blacklisted in any of the groups
     * Uses bitwise operations to check the whitelist bit for the role in merged roles.
     *      Each role uses 2 bits: whitelist (even positions) and blacklist (odd positions).
     *      Example: For role 0, checks bit 0; for role 1, checks bit 2.
     *      Bit pattern examples (6 bits): 000001 = whitelisted role 0, 000100 = whitelisted role 1
     * @param _groups Array of group identifiers to check
     * @param _user The address of the user to check
     * @param _role The role identifier to check (0-127)
     * @return Boolean indicating whether the user has effective permission for the role in any of the groups
     */
    function _doesUserHaveRole(uint16[] memory _groups, address _user, uint8 _role) internal view returns (bool) {
        if (_role >= MAX_ROLES_PER_GROUP) revert InvalidRoleId(_role);

        bytes32 _mergedRoles = _getMergedUserRoles(_user, _groups);
        uint256 _bitPosition = _role * BITS_PER_ROLE + WHITELIST_BIT_OFFSET;
        bool _isWhitelisted = (uint256(_mergedRoles) >> _bitPosition) & 1 != 0;
        
        return _isWhitelisted && !_isUserBlacklistedForRole(_groups, _user, _role);
    }

    /**
     * @notice Checks if a specific role has permission to call a function
     * @dev Uses bitwise operations to efficiently check permission assignment.
     *      Checks the whitelist bit for the role in the function's permission bitmap.
     *      Example: For role 0, checks bit 0; for role 1, checks bit 2.
     *      Bit pattern examples (6 bits): 000001 = role 0 has permission, 000100 = role 1 has permission
     * @param _role The role identifier to check (0-127)
     * @param _functionSig The 4-byte function signature to check permissions for
     * @return Boolean indicating whether the role has permission for the function
     */
    function _doesRoleHavePermission(uint8 _role, bytes4 _functionSig) internal view returns (bool) {
        if (_role >= MAX_ROLES_PER_GROUP) revert InvalidRoleId(_role);

        PermissionManagerStorage storage $ = _getPermissionManagerStorage();
        uint256 _whitelistBitPosition = _role * BITS_PER_ROLE + WHITELIST_BIT_OFFSET;
        return (uint256($.getFunctionRoles[_functionSig]) >> _whitelistBitPosition) & 1 != 0;
    }

    /**
     * @notice Merges user roles across multiple groups using OR operation
     * @dev Combines role bitmaps from all specified groups to create a unified view of user permissions
     * @param _user The address of the user to get merged roles for
     * @param _groups Array of group IDs to merge roles from
     * @return The merged role bitmap combining all groups
     */
    function _getMergedUserRoles(address _user, uint16[] memory _groups) internal view returns (bytes32) {
        PermissionManagerStorage storage $ = _getPermissionManagerStorage();
        bytes32 _mergedRoles = bytes32(0);

        for (uint256 _i; _i < _groups.length; _i++) {
            _mergedRoles |= $.getRolesOnGroup[_groups[_i]][_user];
        }

        return _mergedRoles;
    }

    /* ========== AUTHORIZATION LOGIC ========== */

    /**
     * @notice Authorization modifier that automatically loads applicable permission groups
     * @dev Uses the overridable _loadApplicablePermissionGroups() function to determine groups.
     *      Passes address(this) as context to enable context-aware group loading.
     */
    modifier requiresAuth() {
        uint16[] memory _groups = _loadApplicablePermissionGroups(msg.sender, msg.sig, address(this));
        if (!_canCall(msg.sender, msg.sig, _groups)) revert Unauthorized();
        _;
    }

    /**
     * @notice Virtual function to load applicable permission groups for authorization
     * @dev Can be overridden by inheriting contracts to provide custom group logic based on context
     * param _callingUser The address attempting to perform the action
     * param _functionSig The function being called
     * param _callingContract The contract that initiated the permission check
     * @return Array of group IDs to check for permissions
     */
    function _loadApplicablePermissionGroups(
        address /* _callingUser */,
        bytes4 /* _functionSig */,
        address /* _callingContract */
    ) internal view virtual returns (uint16[] memory) {
        return new uint16[](1);  // Default to group 0
    }

    /**
     * @notice Checks if a user can call a specific function across multiple groups
     * @dev Authorization logic using bitwise operations:
     *      1. Returns true immediately if the function is public
     *      2. Merges user roles from all specified groups using OR operation
     *      3. Extracts blacklisted roles using AND with BLACKLIST_MASK (101010...)
     *      4. Denies access if any blacklisted roles have function permissions
     *      5. Extracts whitelisted roles using AND with WHITELIST_MASK (010101...)
     *      6. Grants access if any whitelisted roles have function permissions
     *      Example: User with roles 000101 (whitelisted role 0, whitelisted role 2) can call function requiring role 0
     *      Example with mergedRoles 000011: User has both whitelist and blacklist for role 0
     *        - _onlyBlacklistedRolesMap = 000011 & 101010... = 000010 (blacklisted role 0)
     *        - _onlyWhitelistedRolesMap = 000011 & 010101... = 000001 (whitelisted role 0)
     *        - If function requires role 0, access is DENIED due to blacklist taking precedence
     * @param _user The address of the user to check permissions for
     * @param _functionSig The 4-byte function signature to check permissions for
     * @param _groups Array of group IDs to check for permissions
     * @return Boolean indicating whether the user can call the function
     */
    function _canCall(address _user, bytes4 _functionSig, uint16[] memory _groups) internal view returns (bool) {
        PermissionManagerStorage storage $ = _getPermissionManagerStorage();

        if ($.isPublicFunction[_functionSig]) return true;

        bytes32 _functionRoles = $.getFunctionRoles[_functionSig];
        if (_functionRoles == bytes32(0)) return false;

        bytes32 _mergedRoles = _getMergedUserRoles(_user, _groups);
        if (_mergedRoles == bytes32(0)) return false;

        bytes32 _onlyBlacklistedRolesMap = _mergedRoles & BLACKLIST_MASK;
        if (_onlyBlacklistedRolesMap & _functionRoles != bytes32(0)) return false;

        bytes32 _onlyWhitelistedRolesMap = _mergedRoles & WHITELIST_MASK;
        return (_onlyWhitelistedRolesMap & _functionRoles) != bytes32(0);
    }

    /* ========== PUBLIC PERMISSION CONFIGURATION LOGIC ========== */

    /**
     * @notice Sets a function to be publicly accessible
     * @dev Initial setup for public permission. Must not be already registered.
     *      Registers the function and sets it as public.
     * @param _functionSig The 4-byte function selector to configure
     */
    function _setPublicPermission(bytes4 _functionSig) internal {
        PermissionManagerStorage storage $ = _getPermissionManagerStorage();

        // Check not already registered
        if ($.isFunctionRegistered[_functionSig]) {
            revert FunctionAlreadyRegistered(_functionSig);
        }

        // Register the function
        $.isFunctionRegistered[_functionSig] = true;
        emit FunctionRegistered(_functionSig);

        // Set public permission to true
        $.isPublicFunction[_functionSig] = true;

        emit FunctionPermissionUpdated(_functionSig, true, $.getFunctionRoles[_functionSig]);
    }

    /**
     * @notice Updates public permission for an already registered function
     * @dev Can only update registered functions. Reverts if not registered.
     *      If disabling public access and function has role permissions, reverts with FunctionHasRolePermissions.
     *      When enabling public access, automatically clears any existing role permissions.
     * @param _functionSig The 4-byte function selector to update
     * @param _enabled Whether the function should be publicly accessible (true) or restricted (false)
     */
    function _updatePublicPermission(bytes4 _functionSig, bool _enabled) internal {
        PermissionManagerStorage storage $ = _getPermissionManagerStorage();

        // Check if registered - revert if not
        if (!$.isFunctionRegistered[_functionSig]) {
            revert FunctionNotRegistered(_functionSig);
        }

        // If disabling public access, ensure no role permissions exist
        if ($.getFunctionRoles[_functionSig] != bytes32(0) && !_enabled) {
            revert FunctionHasRolePermissions(_functionSig);
        }

        // When enabling public access, clear role permissions to avoid conflicts
        $.getFunctionRoles[_functionSig] = bytes32(0);

        // Update public permission
        $.isPublicFunction[_functionSig] = _enabled;

        emit FunctionPermissionUpdated(_functionSig, _enabled, $.getFunctionRoles[_functionSig]);
    }

    /* ========== USER ROLE ASSIGNMENT LOGIC ========== */

    /**
     * @notice Adds a user to a specific role in a group
     * @dev Sets the whitelist bit for the role and clears blacklist bit if previously set.
     *      Uses bitwise OR to set whitelist bit and bitwise AND with NOT to clear blacklist bit.
     *      Example: For role 0, sets bit 0 and clears bit 1.
     *      Bit pattern examples (6 bits): 000000 -> 000001 (add role 0), 000010 -> 000001 (clear blacklist, set whitelist)
     * @param _group The group identifier
     * @param _user The address of the user to add to role
     * @param _role The role identifier to add (0-127)
     */
    function _addUserRole(uint16 _group, address _user, uint8 _role) internal {
        if (_role >= MAX_ROLES_PER_GROUP) revert InvalidRoleId(_role);

        PermissionManagerStorage storage $ = _getPermissionManagerStorage();
        uint256 _whitelistBitPosition = _role * BITS_PER_ROLE + WHITELIST_BIT_OFFSET;
        uint256 _blacklistBitPosition = _role * BITS_PER_ROLE + BLACKLIST_BIT_OFFSET;

        bytes32 _roles = $.getRolesOnGroup[_group][_user];

        // Set whitelist bit / Clear blacklist bit if set
        _roles |= bytes32(1 << _whitelistBitPosition);
        _roles &= ~bytes32(1 << _blacklistBitPosition);

        $.getRolesOnGroup[_group][_user] = _roles;

        emit UserRoleAdded(_user, _group, _role);
    }

    /**
     * @notice Blacklists a user for a specific role in a group
     * @dev Sets the blacklist bit for the role and clears whitelist bit if previously set.
     *      Uses bitwise OR to set blacklist bit and bitwise AND with NOT to clear whitelist bit.
     *      Example: For role 0, sets bit 1 and clears bit 0.
     *      Bit pattern examples (6 bits): 000000 -> 000010 (blacklist role 0), 000001 -> 000010 (clear whitelist, set blacklist)
     * @param _group The group identifier
     * @param _user The address of the user to blacklist
     * @param _role The role identifier to blacklist (0-127)
     */
    function _blacklistUserRole(uint16 _group, address _user, uint8 _role) internal {
        if (_role >= MAX_ROLES_PER_GROUP) revert InvalidRoleId(_role);

        PermissionManagerStorage storage $ = _getPermissionManagerStorage();
        uint256 _whitelistBitPosition = _role * BITS_PER_ROLE + WHITELIST_BIT_OFFSET;
        uint256 _blacklistBitPosition = _role * BITS_PER_ROLE + BLACKLIST_BIT_OFFSET;

        bytes32 _roles = $.getRolesOnGroup[_group][_user];

        // Set blacklist bit / Clear whitelist bit if set
        _roles |= bytes32(1 << _blacklistBitPosition);
        _roles &= ~bytes32(1 << _whitelistBitPosition);

        $.getRolesOnGroup[_group][_user] = _roles;

        emit UserRoleBlacklisted(_user, _group, _role);
    }

    /**
     * @notice Resets a user's role to an uninitialized state (00) in a group
     * @dev Clears both whitelist and blacklist bits for the role using bitwise AND with NOT.
     *      This places the role back into an uninitialized state (neither added nor blacklisted).
     *      Example: For role 0, clears bits 0 and 1.
     *      Bit pattern examples (6 bits): 000011 -> 000000 (reset role 0), 001100 -> 000000 (reset role 1)
     * @param _group The group identifier
     * @param _user The address of the user
     * @param _role The role identifier to reset (0-127)
     */
    function _resetUserRole(uint16 _group, address _user, uint8 _role) internal {
        if (_role >= MAX_ROLES_PER_GROUP) revert InvalidRoleId(_role);

        PermissionManagerStorage storage $ = _getPermissionManagerStorage();
        uint256 _whitelistBitPosition = _role * BITS_PER_ROLE + WHITELIST_BIT_OFFSET;
        uint256 _blacklistBitPosition = _role * BITS_PER_ROLE + BLACKLIST_BIT_OFFSET;

        bytes32 _roles = $.getRolesOnGroup[_group][_user];

        // Clear both bits to return to uninitialized state (00)
        _roles &= ~bytes32(1 << _whitelistBitPosition);
        _roles &= ~bytes32(1 << _blacklistBitPosition);

        $.getRolesOnGroup[_group][_user] = _roles;

        emit UserRoleReset(_user, _group, _role);
    }

    /* ========== ROLE PERMISSION CONFIGURATION LOGIC ========== */

    /**
     * @notice Sets permissions for multiple roles to call a specific function
     * @dev Initial setup for role-based permissions. Must not be already registered.
     *      Registers the function and sets role permissions.
     * @param _functionSig The 4-byte function selector to configure
     * @param _roleIds Array of role identifiers (0-127) that can call this function
     */
    function _setRolesPermission(
        bytes4 _functionSig,
        uint8[] memory _roleIds
    ) internal {
        if (_roleIds.length == 0) revert EmptyRolesArray();

        PermissionManagerStorage storage $ = _getPermissionManagerStorage();

        // Check not already registered
        if ($.isFunctionRegistered[_functionSig]) {
            revert FunctionAlreadyRegistered(_functionSig);
        }

        // Register the function
        $.isFunctionRegistered[_functionSig] = true;
        emit FunctionRegistered(_functionSig);

        // Build the role permission bitmap for all roles
        bytes32 _functionRoles;
        for (uint256 _i = 0; _i < _roleIds.length; _i++) {
            uint8 _role = _roleIds[_i];
            if (_role >= MAX_ROLES_PER_GROUP) revert InvalidRoleId(_role);

            _functionRoles = _applyRoleBits(_functionRoles, _role, true);
        }

        $.getFunctionRoles[_functionSig] = _functionRoles;

        emit FunctionPermissionUpdated(_functionSig, $.isPublicFunction[_functionSig], _functionRoles);
    }

    /**
     * @notice Updates permission for a single role on an existing function at runtime
     * @dev Uses bitwise operations to add or remove role permission from the function role bitmap.
     *      Can only update registered functions. Reverts if not registered.
     *      When _enabled is true: Sets both whitelist and blacklist bits for the role.
     *      When _enabled is false: Clears both whitelist and blacklist bits for the role.
     * @param _functionSig The 4-byte function selector to update
     * @param _role The role identifier (0-127) to update permission for
     * @param _enabled Whether to grant permission (true) or revoke permission (false)
     */
    function _updateRolePermission(bytes4 _functionSig, uint8 _role, bool _enabled) internal {
        if (_role >= MAX_ROLES_PER_GROUP) revert InvalidRoleId(_role);

        PermissionManagerStorage storage $ = _getPermissionManagerStorage();

        // Check if registered - revert if not
        if (!$.isFunctionRegistered[_functionSig]) {
            revert FunctionNotRegistered(_functionSig);
        }
        if ($.getFunctionRoles[_functionSig] == bytes32(0) && !_enabled) {
            revert FunctionHasNoPermissions(_functionSig);
        }
        $.isPublicFunction[_functionSig] = false;

        bytes32 _currentRoles = $.getFunctionRoles[_functionSig];

        // Apply the role bits using the helper function
        bytes32 _newRoles = _applyRoleBits(_currentRoles, _role, _enabled);

        $.getFunctionRoles[_functionSig] = _newRoles;

        emit FunctionPermissionUpdated(_functionSig, $.isPublicFunction[_functionSig], _newRoles);
    }

    /**
     * @notice Resets permissions for a specific function
     * @dev Clears both public and role-based permissions for the specified function.
     *      Also unregisters the function to allow re-initialization.
     *      WARNING: This does NOT reset user role assignments, only function permissions.
     * @param _functionSig The 4-byte function selector to reset
     */
    function _resetPermissions(bytes4 _functionSig) internal {
        PermissionManagerStorage storage $ = _getPermissionManagerStorage();

        $.isPublicFunction[_functionSig] = false;
        $.getFunctionRoles[_functionSig] = bytes32(0);
        $.isFunctionRegistered[_functionSig] = false;

        emit FunctionPermissionsReset(_functionSig);
    }

    /* ========== GROUP MANAGEMENT ========== */

    /**
     * @notice Removes all roles from a user in a specific group
     * @dev Sets the user's role bitmap to zero for the specified group
     * @param _group The group identifier
     * @param _user The address of the user whose roles should be reset
     */
    function _resetUserRolesInGroup(uint16 _group, address _user) internal {
        PermissionManagerStorage storage $ = _getPermissionManagerStorage();
        $.getRolesOnGroup[_group][_user] = bytes32(0);
        emit UserRolesReset(_user, _group);
    }

    /* ======== PRIVATE HELPER FUNCTIONS ======== */

    /**
     * @notice Private helper to apply or remove a role's permission bits to a function role bitmap
     * @dev Calculates bit positions and applies OR/AND operations for whitelist and blacklist bits.
     *      This function encapsulates the common bit manipulation logic used by both
     *      _setRolesPermission and _updateRolePermission.
     * @param _currentRoles The current role bitmap for the function
     * @param _role The role identifier (0-127) - caller must validate this
     * @param _enabled Whether to add (true) or remove (false) the role bits
     * @return Updated role bitmap with the role bits added or removed
     */
    function _applyRoleBits(bytes32 _currentRoles, uint8 _role, bool _enabled) private pure returns (bytes32) {
        uint256 _whitelistBitPosition = _role * BITS_PER_ROLE + WHITELIST_BIT_OFFSET;
        uint256 _blacklistBitPosition = _role * BITS_PER_ROLE + BLACKLIST_BIT_OFFSET;

        if (_enabled) {
            // Add the role permission bits
            _currentRoles |= bytes32(1 << _whitelistBitPosition);
            _currentRoles |= bytes32(1 << _blacklistBitPosition);
        } else {
            // Remove the role permission bits
            _currentRoles &= ~bytes32(1 << _whitelistBitPosition);
            _currentRoles &= ~bytes32(1 << _blacklistBitPosition);
        }

        return _currentRoles;
    }

    /* ======== PRIVATE VIEW/PURE FUNCTIONS ======== */

    /**
     * @notice Retrieves the PermissionManagerStorage struct from the storage slot
     * @dev Returns the PermissionManagerStorage struct
     */
    function _getPermissionManagerStorage()
        private
        pure
        returns (PermissionManagerStorage storage $)
    {
        // Use assembly to simply slot the storage location into a variable
        // solhint-disable-next-line no-inline-assembly
        assembly {
            $.slot := PERMISSION_MANAGER_CORE_STORAGE_SLOT
        }
    }
}
