// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {StorageLayout} from "./storage/StorageLayout.sol";
import {PermissionManagerCore} from "libs/PermissionManager/PermissionManagerCore.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";
import {IUUPSSynchronousUpgradeable} from "libs/UUPS/interface/IUUPSSynchronousUpgradeable.sol";
import {IUUPSAsynchronousUpgradeable} from "libs/UUPS/interface/IUUPSAsynchronousUpgradeable.sol";
import {SygTokenChecker} from "apps/tokenization/SygToken/contracts/utils/SygTokenChecker.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title TokenManager
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Manages token deployment, upgrades, and configuration for SygToken instances
 * @dev This contract handles all token-related operations including deployment, upgrades.
 */
contract TokenManager is StorageLayout, PermissionManagerCore {
    /* ======== CONSTANTS ======== */

    uint16 private constant MANUAL_GROUP_RESERVE = 1000;
    uint16 private constant MAX_GROUP_IDS = 15;

    /* ======== ERRORS ======== */

    error InvalidToken(address _token);
    error AlreadyUpgraded(address _implementation);
    error InvalidImplementation(address _implementation);
    error CustomGroupIdAlreadyEnabled(address _token);
    error TooManyGroupIds(uint256 provided, uint256 maximum);
    error InvalidManualGroupId(uint16 groupId, uint16 maximum);
    error GroupZeroReservedForFactory();
    error SameImplementation(address _implementation);

    /* ======== EVENTS ======== */

    event SygTokenImplementationUpdated(address indexed oldImplementation, address indexed newImplementation);
    event TokenDeployed(address indexed token, address implementation, bytes initData, uint16[] groupIds);
    event TokenGroupIdsUpdated(address indexed token, uint16[] newGroupIds);
    event TokenUpgradeScheduled(address indexed token, address indexed newImplementation);
    event TokenUpgraded(address indexed token, address indexed newImplementation);
    event TokenUpgradeCanceled(address indexed token);
    event CustomGroupIdEnabled(address indexed token, uint16 customGroupId);
    event TokenDestroyScheduled(address indexed token, address indexed destroyedImplementation);
    event TokenDestroyed(address indexed token, address indexed destroyedImplementation);

    /* ======== INITIALIZER ======== */

    /**
     * @notice Initializes the TokenManager with the initial implementation address
     * @dev Internal function called during contract initialization to set up token deployment capabilities.
     *      Only sets nextCustomGroupId if it has not been initialized yet (prevents reset on upgrades).
     * @param _initialImplementation The address of the implementation contract used for token deployments
     */
    function _tokenManager_init(address _initialImplementation) internal {
        _updateSygTokenImplementation(_initialImplementation);
        if (nextCustomGroupId == 0) {
            nextCustomGroupId = MANUAL_GROUP_RESERVE + 1;
        }
    }

    /* ======== EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Updates the SygToken implementation address
     * @param _newImplementation The new implementation address
     */
    function updateSygTokenImplementation(address _newImplementation) external requiresAuth {
        address _oldImplementation = getSygTokenImplementation;
        if (_oldImplementation == _newImplementation) {
            revert SameImplementation(_newImplementation);
        }
        _updateSygTokenImplementation(_newImplementation);
    }

    /**
     * @notice Deploys a new token with specified token configuration and group IDs
     * @param _name The name of the token
     * @param _symbol The symbol of the token
     * @param _decimals The number of decimals for the token
     * @param _tokenURI The URI for token metadata
     * @param _groupIds The manual group IDs for the token (must be in range 1-1000, group 0 is reserved for SygFactory administrative operations), maximum 15 IDs
     * @param _timelockDelaySeconds The delay in seconds before upgrades can be executed on the token
     * @return _token The deployed token address
     */
    function deployToken(
        string memory _name,
        string memory _symbol,
        uint8 _decimals,
        string memory _tokenURI,
        uint16[] memory _groupIds,
        uint256 _timelockDelaySeconds
    ) external requiresAuth returns (address _token) {
        if (_groupIds.length > MAX_GROUP_IDS) {
            revert TooManyGroupIds(_groupIds.length, MAX_GROUP_IDS);
        }
        _validateManualGroupIds(_groupIds);

        address _implementation = getSygTokenImplementation;
        bytes memory _data = abi.encodeWithSignature(
            "initialize(string,string,uint8,string,address,uint256)",
            _name,
            _symbol,
            _decimals,
            _tokenURI,
            address(this),
            _timelockDelaySeconds
        );
        UUPSProxy _tokenInstance = new UUPSProxy(_implementation, _data);
        _token = address(_tokenInstance);

        tokenInfoMap[_token] = TokenInfo({
            tokenAddress: _token,
            groupIds: _convertToFixedGroupIds(_groupIds),
            implementationAddress: _implementation,
            customGroupId: 0
        });

        _addUserRole(DEFAULT_GROUP, _token, uint8(Role.TOKEN));

        emit TokenDeployed(_token, _implementation, _data, _groupIds);
        return _token;
    }

    /**
     * @notice Updates group IDs for a token
     * @param _token The token address
     * @param _groupIds The new group IDs for the token (must be in range 1-1000, group 0 is reserved for SygFactory administrative operations), maximum 15 IDs
     */
    function updateTokenGroupIds(address _token, uint16[] memory _groupIds) external requiresAuth {
        if (tokenInfoMap[_token].tokenAddress == address(0)) {
            revert InvalidToken(_token);
        }
        if (_groupIds.length > MAX_GROUP_IDS) {
            revert TooManyGroupIds(_groupIds.length, MAX_GROUP_IDS);
        }
        _validateManualGroupIds(_groupIds);

        tokenInfoMap[_token].groupIds = _convertToFixedGroupIds(_groupIds);
        emit TokenGroupIdsUpdated(_token, _groupIds);
    }

    /**
     * @notice Enables a custom group ID for a token
     * @param _token The token address
    */
    function enableCustomGroupId(address _token) external requiresAuth {
        if (tokenInfoMap[_token].tokenAddress == address(0)) {
            revert InvalidToken(_token);
        }
        if (tokenInfoMap[_token].customGroupId != 0) {
            revert CustomGroupIdAlreadyEnabled(_token);
        }
        tokenInfoMap[_token].customGroupId = nextCustomGroupId;
        nextCustomGroupId++;
        emit CustomGroupIdEnabled(_token, tokenInfoMap[_token].customGroupId);
    }

    /**
     * @notice Upgrades a token to the latest implementation
     * @dev Supports both synchronous (immediate) and asynchronous (delayed) UUPS upgrades.
     *      For synchronous upgrades, the implementation is changed immediately and state is updated.
     *      For asynchronous upgrades, the upgrade is scheduled and executeTokenUpgrade must be called later.
     *      Detection is done by checking if the implementation address has changed after the upgrade call.
     * @param _token The token address to upgrade
     * @param _data The data to call on upgrade
     */
    function upgradeToken(address _token, bytes memory _data) external requiresAuth {
        if (tokenInfoMap[_token].tokenAddress == address(0)) {
            revert InvalidToken(_token);
        }
        address _newImpl = getSygTokenImplementation;
        address _currentImpl = IUUPSSynchronousUpgradeable(_token).getImplementation();
        if (_newImpl == _currentImpl) {
            revert AlreadyUpgraded(_newImpl);
        }

        // Call upgradeToAndCall (works for both synchronous and asynchronous)
        IUUPSSynchronousUpgradeable(_token).upgradeToAndCall(_newImpl, _data);

        // Check if the implementation has actually changed
        // - Synchronous: implementation changes immediately
        // - Asynchronous: implementation remains unchanged (upgrade is scheduled)
        address _actualImpl = IUUPSSynchronousUpgradeable(_token).getImplementation();
        if (_actualImpl == _newImpl) {
            tokenInfoMap[_token].implementationAddress = _actualImpl;
            emit TokenUpgraded(_token, _newImpl);
        } else {
            emit TokenUpgradeScheduled(_token, _newImpl);
        }
    }

    /**
     * @notice Destroys a token by upgrading it to the destroyed implementation
     * @dev Supports both synchronous (immediate) and asynchronous (delayed) UUPS upgrades.
     *      For synchronous upgrades, the implementation is changed immediately and state is updated.
     *      For asynchronous upgrades, the upgrade is scheduled and executeTokenUpgrade must be called later.
     *      Detection is done by checking if the implementation address has changed after the upgrade call.
     * @param _token The token address to destroy
     */
    function destroyToken(address _token) external requiresAuth {
        if (tokenInfoMap[_token].tokenAddress == address(0)) {
            revert InvalidToken(_token);
        }

        address _destroyedImpl = getSygTokenDestroyedImplementation;

        // Call upgradeToAndCall with empty data (no re-initialization needed for destroyed implementation)
        IUUPSSynchronousUpgradeable(_token).upgradeToAndCall(_destroyedImpl, "");

        // Check if the implementation has actually changed
        // - Synchronous: implementation changes immediately
        // - Asynchronous: implementation remains unchanged (upgrade is scheduled)
        address _actualImpl = IUUPSSynchronousUpgradeable(_token).getImplementation();
        if (_actualImpl == _destroyedImpl) {
            tokenInfoMap[_token].implementationAddress = _actualImpl;
            emit TokenDestroyed(_token, _destroyedImpl);
        } else {
            emit TokenDestroyScheduled(_token, _destroyedImpl);
        }
    }

    /**
     * @notice Executes a scheduled token upgrade after the timelock delay
     * @dev Only applicable for asynchronous (timelock) upgrades
     *      Emits TokenDestroyed if the finalized implementation is the destroyed implementation,
     *      otherwise emits TokenUpgraded
     * @param _token The token address to complete the upgrade for
     */
    function executeTokenUpgrade(address _token) external requiresAuth {
        if (tokenInfoMap[_token].tokenAddress == address(0)) {
            revert InvalidToken(_token);
        }
        IUUPSAsynchronousUpgradeable(_token).executeUpgrade();
        // Update the implementation address after successful execution
        address _newImpl = IUUPSSynchronousUpgradeable(_token).getImplementation();
        tokenInfoMap[_token].implementationAddress = _newImpl;

        // Emit the appropriate event based on the finalized implementation
        if (_newImpl == getSygTokenDestroyedImplementation) {
            emit TokenDestroyed(_token, _newImpl);
        } else {
            emit TokenUpgraded(_token, _newImpl);
        }
    }

    /**
     * @notice Cancels a scheduled token upgrade
     * @dev Only applicable for asynchronous (timelock) upgrades
     * @param _token The token address to cancel the upgrade for
     */
    function cancelTokenUpgrade(address _token) external requiresAuth {
        if (tokenInfoMap[_token].tokenAddress == address(0)) {
            revert InvalidToken(_token);
        }
        IUUPSAsynchronousUpgradeable(_token).cancelUpgrade();
        emit TokenUpgradeCanceled(_token);
    }

    /* ======== INTERNAL/PRIVATE STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Validates that all group IDs are within the manual group range (1-1000) and not group 0
     * @dev Group 0 (DEFAULT_GROUP) is reserved exclusively for SygFactory administrative operations
     * @param _groupIds The array of group IDs to validate
     */
    function _validateManualGroupIds(uint16[] memory _groupIds) private pure {
        for (uint256 _i; _i < _groupIds.length; _i++) {
            if (_groupIds[_i] == DEFAULT_GROUP) {
                revert GroupZeroReservedForFactory();
            }
            if (_groupIds[_i] > MANUAL_GROUP_RESERVE) {
                revert InvalidManualGroupId(_groupIds[_i], MANUAL_GROUP_RESERVE);
            }
        }
    }

    /**
     * @notice Converts dynamic array to fixed-size array for storage
     * @param _groupIds The dynamic array of group IDs
     * @return _groupIdsArray The fixed-size array with size in slot 0 and IDs in slots 1-MAX_GROUP_IDS
     */
    function _convertToFixedGroupIds(uint16[] memory _groupIds) private pure returns (uint16[16] memory) {
        uint16[16] memory _groupIdsArray;
        _groupIdsArray[0] = uint16(_groupIds.length); // Store size in first slot
        for (uint256 _i; _i < _groupIds.length; _i++) {
            _groupIdsArray[_i + 1] = _groupIds[_i]; // Store actual IDs starting from slot 1
        }
        return _groupIdsArray;
    }

    /**
     * @notice Updates the SygToken implementation address (private version without auth)
     * @param _newImplementation The new implementation address
     */
    function _updateSygTokenImplementation(address _newImplementation) private {
        if (!SygTokenChecker.isSygToken(_newImplementation)) {
            revert InvalidImplementation(_newImplementation);
        }

        address _oldImplementation = getSygTokenImplementation;
        getSygTokenImplementation = _newImplementation;
        emit SygTokenImplementationUpdated(_oldImplementation, _newImplementation);
    }

    /* ======== EXTERNAL/PUBLIC VIEW/PURE FUNCTIONS ======== */

    /**
     * @notice Gets token information with properly formatted group IDs
     * @param _tokenAddress The address of the token
     * @return tokenAddress The token address
     * @return groupIds Dynamic array containing only the actual group IDs
     * @return implementationAddress The implementation address
     * @return customGroupId The custom group ID (0 if not enabled)
     */
    function getTokenInfo(address _tokenAddress) external view returns (
        address tokenAddress,
        uint16[] memory groupIds,
        address implementationAddress,
        uint16 customGroupId
    ) {
        TokenInfo storage _info = tokenInfoMap[_tokenAddress];
        
        // Get the actual number of group IDs from the first element
        uint16 _groupIdCount = _info.groupIds[0];

        // Create dynamic array with only the actual group IDs
        groupIds = new uint16[](_groupIdCount);
        for (uint16 _i; _i < _groupIdCount; _i++) {
            groupIds[_i] = _info.groupIds[_i + 1];
        }
        
        return (
            _info.tokenAddress,
            groupIds,
            _info.implementationAddress,
            _info.customGroupId
        );
    }
}
