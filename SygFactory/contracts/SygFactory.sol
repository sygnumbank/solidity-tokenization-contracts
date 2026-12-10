// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Initializable} from "libs/Initializable/Initializable.sol";
import {UUPSTimelockUpgradeable} from "libs/UUPS/UUPSTimelockUpgradeable.sol";
import {IERC20} from "libs/ERC20/interfaces/IERC20.sol";
import {IPausable} from "libs/Pausable/interfaces/IPausable.sol";
import {RolesManager} from "./RolesManager.sol";
import {TokenManager} from "./TokenManager.sol";
import {ISygToken} from "apps/tokenization/SygToken/interfaces/ISygToken.sol";
import {Uint8ArrayUtils} from "libs/utils/array/Uint8ArrayUtils.sol";
import {
    ISygDestroyedImplementation
} from "apps/tokenization/SygTokenDestroyed/contracts/interfaces/ISygDestroyedImplementation.sol";

/**
 * @title SygFactory
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Factory contract for deploying and managing SygToken instances with role-based access control
 * @dev This contract manages the creation and configuration of tokenized assets.
 *      It provides functionality for deploying new tokens, managing their permissions,
 *      and maintaining a registry of all created tokens.
 *      Uses UUPSTimelockUpgradeable for secure, delayed upgrades.
 */
// TODO: Inherit from ISygFactory
/**
 * @custom:security-contact blockchain@sygnum.com
 */
contract SygFactory is Initializable, UUPSTimelockUpgradeable, RolesManager, TokenManager, Uint8ArrayUtils {
    /* ======== ERRORS ======== */

    error ContractNotInitializedAfterUpgrade();
    error InvalidDestroyedImplementation(address implementation);
    error InvalidPlatformAdmin(address platformAdmin);
    error InvalidRoleManager(address roleManager);

    /* ======== INITIALIZER ======== */
    
    /**
     * @notice Initializes the SygFactory contract
     * @param _initialImplementation The initial implementation address
     * @param _destroyedImplementation The destroyed implementation address for SygTokenDestroyed
     * @param _platformAdmin The address to be assigned the PLATFORM_ADMIN role
     * @param _roleManager The address to be assigned the ROLE_MANAGER role
     * @param _timelockDelaySeconds The delay in seconds before upgrades can be executed
     */
    function initialize(
        address _initialImplementation,
        address _destroyedImplementation,
        address _platformAdmin,
        address _roleManager,
        uint256 _timelockDelaySeconds
    ) external onlyProxy initializer {
        // Validate inputs
        // Note: _initialImplementation validation happens in _tokenManager_init -> _updateSygTokenImplementation
        if (_destroyedImplementation.code.length == 0 || !ISygDestroyedImplementation(_destroyedImplementation).isSygTokenDestroyedImplementation()) {
            revert InvalidDestroyedImplementation(_destroyedImplementation);
        }
        if (_platformAdmin == address(0)) {
            revert InvalidPlatformAdmin(_platformAdmin);
        }
        if (_roleManager == address(0)) {
            revert InvalidRoleManager(_roleManager);
        }

        _tokenManager_init(_initialImplementation);
        if (getSygTokenDestroyedImplementation == address(0)) {
            getSygTokenDestroyedImplementation = _destroyedImplementation;
        }
        _UUPSTimelock_init(_timelockDelaySeconds);

        /* ======== SET ROLES ======== */

        // Set initial PLATFORM_ADMIN role
        _addUserRole(DEFAULT_GROUP, _platformAdmin, uint8(Role.PLATFORM_ADMIN));
        // Set initial roles for the role manager
        _addUserRole(DEFAULT_GROUP, _roleManager, uint8(Role.ROLE_MANAGER));


        /* ======== SYGFACTORY PERMISSIONS ======== */

        // PUBLIC PERMISSIONS
        _setPublicPermission(this.executeUpgrade.selector);
        _setPublicPermission(this.executeTokenUpgrade.selector);

        // Functions that can be called by PLATFORM_ADMIN only
        _setRolesPermission(this.cancelUpgrade.selector, _uint8Array(uint8(Role.PLATFORM_ADMIN)));
        _setRolesPermission(this.updateSygTokenImplementation.selector, _uint8Array(uint8(Role.PLATFORM_ADMIN)));
        _setRolesPermission(this.upgradeToAndCall.selector, _uint8Array(uint8(Role.PLATFORM_ADMIN)));
        _setRolesPermission(this.upgradeToken.selector, _uint8Array(uint8(Role.PLATFORM_ADMIN)));
        _setRolesPermission(this.cancelTokenUpgrade.selector, _uint8Array(uint8(Role.PLATFORM_ADMIN)));
        _setRolesPermission(this.destroyToken.selector, _uint8Array(uint8(Role.PLATFORM_ADMIN)));
        _setRolesPermission(this.updatePlatformAdmin.selector, _uint8Array(uint8(Role.PLATFORM_ADMIN)));
        _setRolesPermission(this.updateRoleManager.selector, _uint8Array(uint8(Role.PLATFORM_ADMIN)));
        _setRolesPermission(this.updatePauser.selector, _uint8Array(uint8(Role.PLATFORM_ADMIN)));

        // Functions that can be called by ROLE_MANAGER only
        _setRolesPermission(this.updateOperator.selector, _uint8Array(uint8(Role.ROLE_MANAGER)));
        _setRolesPermission(this.updateSystem.selector, _uint8Array(uint8(Role.ROLE_MANAGER)));
        _setRolesPermission(this.enableCustomGroupId.selector, _uint8Array(uint8(Role.ROLE_MANAGER)));
        _setRolesPermission(this.updateTokenGroupIds.selector, _uint8Array(uint8(Role.ROLE_MANAGER)));

        // Functions that can be called by OPERATOR only
        _setRolesPermission(this.deployToken.selector, _uint8Array(uint8(Role.OPERATOR)));

        // Functions shared by multiple roles for managing token users
        _setRolesPermission(this.updateTokenUser.selector, _uint8Array(uint8(Role.OPERATOR), uint8(Role.SYSTEM), uint8(Role.TOKEN)));
        _setRolesPermission(this.blacklistTokenUser.selector, _uint8Array(uint8(Role.OPERATOR), uint8(Role.SYSTEM), uint8(Role.TOKEN)));
        _setRolesPermission(this.updateMinterBurner.selector, _uint8Array(uint8(Role.ROLE_MANAGER), uint8(Role.TOKEN)));
        _setRolesPermission(this.updateTokenUserManager.selector, _uint8Array(uint8(Role.ROLE_MANAGER), uint8(Role.TOKEN)));

        /* ======== SYGTOKEN PERMISSIONS ======== */

        // PUBLIC PERMISSIONS for ERC20 functions
        _setPublicPermission(IERC20.transferFrom.selector);
        _setPublicPermission(IERC20.permit.selector);

        // Functions that can be called by PLATFORM_ADMIN only
        _setRolesPermission(ISygToken.updatePricefeedOracleAddress.selector, _uint8Array(uint8(Role.PLATFORM_ADMIN)));

        // Functions that can be called by ROLE_MANAGER only
        _setRolesPermission(ISygToken.updateMinterBurner.selector, _uint8Array(uint8(Role.ROLE_MANAGER)));
        _setRolesPermission(ISygToken.updateTokenUserManager.selector, _uint8Array(uint8(Role.ROLE_MANAGER)));

        // Functions that can be called by OPERATOR only
        _setRolesPermission(ISygToken.forcedTransfer.selector, _uint8Array(uint8(Role.OPERATOR)));
        _setRolesPermission(ISygToken.updateTokenURI.selector, _uint8Array(uint8(Role.OPERATOR)));
        _setRolesPermission(ISygToken.recoverFunds.selector, _uint8Array(uint8(Role.OPERATOR)));

        // Functions that can be called by PAUSER only
        _setRolesPermission(IPausable.pause.selector, _uint8Array(uint8(Role.PAUSER)));
        _setRolesPermission(IPausable.unpause.selector, _uint8Array(uint8(Role.PAUSER)));

        // Functions that can be called by TOKEN_USER only
        _setRolesPermission(IERC20.transfer.selector, _uint8Array(uint8(Role.TOKEN_USER)));
        _setRolesPermission(IERC20.approve.selector, _uint8Array(uint8(Role.TOKEN_USER)));

        // Functions shared by multiple roles
        _setRolesPermission(ISygToken.updateTokenUser.selector, _uint8Array(uint8(Role.OPERATOR), uint8(Role.TOKEN_USER_MANAGER)));
        _setRolesPermission(ISygToken.blacklistTokenUser.selector, _uint8Array(uint8(Role.OPERATOR), uint8(Role.TOKEN_USER_MANAGER)));
        _setRolesPermission(ISygToken.mint.selector, _uint8Array(uint8(Role.OPERATOR), uint8(Role.MINTER_BURNER), uint8(Role.SYSTEM)));
        _setRolesPermission(ISygToken.burn.selector, _uint8Array(uint8(Role.OPERATOR), uint8(Role.MINTER_BURNER), uint8(Role.SYSTEM)));
    }

    /* ======== INTERNAL/PRIVATE STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Loads applicable permission groups based on calling context
     * @dev When called via staticcall from a token contract, msg.sender is the token address.
     *      Uses this to look up token-specific groups from tokenInfoMap.
     *      For direct calls to SygFactory, returns default group.
     * param _callingUser The address attempting to perform the action
     * param _functionSig The function being called
     * @param _callingContract The contract that initiated the permission check
     * @return Array of group IDs applicable for this authorization check
     */
    function _loadApplicablePermissionGroups(
        address /* _callingUser */,
        bytes4 /* _functionSig */,
        address _callingContract
    ) internal view virtual override returns (uint16[] memory) {
        // Check if _callingContract is a known token
        TokenInfo storage _info = tokenInfoMap[_callingContract];

        // If not a registered token, return default group
        if (_info.tokenAddress == address(0)) {
            // Calling contract is not a token (direct call to SygFactory) - return default group
            uint16[] memory _defaultGroup = new uint16[](1);
            _defaultGroup[0] = DEFAULT_GROUP;
            return _defaultGroup;
        }

        // Context is a registered token - return its groups
        uint16 _groupIdCount = _info.groupIds[0];

        // If no custom group, return standard groups
        if (_info.customGroupId == 0) {
            uint16[] memory _standardGroups = new uint16[](_groupIdCount);
            for (uint16 _i = 0; _i < _groupIdCount; _i++) {
                _standardGroups[_i] = _info.groupIds[_i + 1];
            }
            return _standardGroups;
        }

        // Include custom group
        uint16[] memory _allGroups = new uint16[](_groupIdCount + 1);
        for (uint16 _i = 0; _i < _groupIdCount; _i++) {
            _allGroups[_i] = _info.groupIds[_i + 1];
        }
        _allGroups[_groupIdCount] = _info.customGroupId;
        return _allGroups;
    }

    /**
     * @notice Authorizes upgrade to a new implementation
     * @dev Only callable by accounts with appropriate authorization
     */
    function _authorizeUpgrade(
        address,
        bytes memory
    ) internal view virtual override requiresAuth {}

    /**
     * @notice Hook that is called before an upgrade is executed
     * @dev Resets the initialized state and clears all configured permissions before upgrade.
     *      This allows re-initialization with fresh permissions after upgrade.
     *      Only resets when calldata is provided (i.e. re-initialization is expected).
     *      Empty calldata allows code-only upgrades without re-initialization.
     *      The _postUpgradeToAndCallUUPS hook enforces that initialization happened,
     *      so passing non-initialize calldata will revert the entire transaction.
     */
    function _preUpgradeToAndCallUUPS(address, bytes memory _data) internal virtual override {
        if (_data.length >= 4) {
            _resetInitialized();
            // Reset all permission configurations for SygFactory functions
            _resetPermissions(this.executeUpgrade.selector);
            _resetPermissions(this.executeTokenUpgrade.selector);
            _resetPermissions(this.cancelUpgrade.selector);
            _resetPermissions(this.updateSygTokenImplementation.selector);
            _resetPermissions(this.upgradeToAndCall.selector);
            _resetPermissions(this.upgradeToken.selector);
            _resetPermissions(this.cancelTokenUpgrade.selector);
            _resetPermissions(this.destroyToken.selector);
            _resetPermissions(this.updatePlatformAdmin.selector);
            _resetPermissions(this.updateRoleManager.selector);
            _resetPermissions(this.updatePauser.selector);
            _resetPermissions(this.updateOperator.selector);
            _resetPermissions(this.updateSystem.selector);
            _resetPermissions(this.enableCustomGroupId.selector);
            _resetPermissions(this.updateTokenGroupIds.selector);
            _resetPermissions(this.deployToken.selector);
            _resetPermissions(this.updateTokenUser.selector);
            _resetPermissions(this.blacklistTokenUser.selector);
            _resetPermissions(this.updateMinterBurner.selector);
            _resetPermissions(this.updateTokenUserManager.selector);
            // Reset SygToken permissions
            _resetPermissions(IERC20.transferFrom.selector);
            _resetPermissions(IERC20.permit.selector);
            _resetPermissions(ISygToken.updatePricefeedOracleAddress.selector);
            _resetPermissions(ISygToken.updateMinterBurner.selector);
            _resetPermissions(ISygToken.updateTokenUserManager.selector);
            _resetPermissions(ISygToken.forcedTransfer.selector);
            _resetPermissions(ISygToken.updateTokenURI.selector);
            _resetPermissions(ISygToken.recoverFunds.selector);
            _resetPermissions(IPausable.pause.selector);
            _resetPermissions(IPausable.unpause.selector);
            _resetPermissions(IERC20.transfer.selector);
            _resetPermissions(IERC20.approve.selector);
            _resetPermissions(ISygToken.updateTokenUser.selector);
            _resetPermissions(ISygToken.blacklistTokenUser.selector);
            _resetPermissions(ISygToken.mint.selector);
            _resetPermissions(ISygToken.burn.selector);
        }
    }

    /**
     * @notice Hook that is called after an upgrade is executed
     * @dev Enforces that initialization must happen after upgrade
     */
    function _postUpgradeToAndCallUUPS(
        address,
        bytes memory
    ) internal virtual override {
        // Enforce that initialization must happen after upgrade
        if (!isInitialized()) {
            revert ContractNotInitializedAfterUpgrade();
        }
    }
}
