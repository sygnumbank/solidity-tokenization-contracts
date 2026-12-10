// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {ISygFactory} from "apps/tokenization/SygFactory/interfaces/ISygFactory.sol";

/**
 * @title TestHelper
 * @notice Shared mocks and utilities for SygToken tests
 */
contract TestHelper is Test {
    // Shared test addresses
    address constant TEST_USER = address(0x1);
    address constant TEST_ADMIN = address(0x2);
    address constant TEST_PERMISSION_MANAGER = address(0x3);
}

/**
 * @title MockSygFactory
 * @notice Mock implementation of ISygFactory for testing
 */
contract MockSygFactory is ISygFactory {
    // Storage for mock data
    mapping(address => TokenInfoData) public tokenInfos;
    mapping(address => mapping(uint16 => RoleData)) internal roleData;

    struct TokenInfoData {
        address tokenAddress;
        uint16[] groupIds;
        address implementationAddress;
        uint16 customGroupId;
    }

    struct RoleData {
        mapping(address => bool) roleManager;
        mapping(address => bool) operator;
        mapping(address => bool) system;
        mapping(address => bool) pauser;
        mapping(address => bool) minterBurner;
        mapping(address => bool) tokenUserManager;
        mapping(address => bool) tokenUser;
        mapping(address => bool) token;
    }

    // Track calls for verification
    mapping(uint16 => mapping(address => bool)) public updateTokenUserCalls;
    mapping(uint16 => mapping(address => bool)) public blacklistTokenUserCalls;

    /* ======== ROLE CHECKING FUNCTIONS ======== */

    function isRoleManager(address _account, uint16[] memory _groupIds) external view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return _checkRole(_account, _effectiveGroupIds, "ROLE_MANAGER");
    }

    function isOperator(address _account, uint16[] memory _groupIds) external view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return _checkRole(_account, _effectiveGroupIds, "OPERATOR");
    }

    function isSystem(address _account, uint16[] memory _groupIds) external view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return _checkRole(_account, _effectiveGroupIds, "SYSTEM");
    }

    function isPauser(address _account, uint16[] memory _groupIds) external view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return _checkRole(_account, _effectiveGroupIds, "PAUSER");
    }

    function isMinterBurner(address _account, uint16[] memory _groupIds) external view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return _checkRole(_account, _effectiveGroupIds, "MINTER_BURNER");
    }

    function isTokenUserManager(address _account, uint16[] memory _groupIds) external view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return _checkRole(_account, _effectiveGroupIds, "TOKEN_USER_MANAGER");
    }

    function isToken(address _account, uint16[] memory _groupIds) external view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return _checkRole(_account, _effectiveGroupIds, "TOKEN");
    }

    function isTokenUser(address _account, uint16[] memory _groupIds) external view returns (bool) {
        uint16[] memory _effectiveGroupIds = _groupIds.length == 0 ? _loadApplicablePermissionGroups(_account, bytes4(0), msg.sender) : _groupIds;
        return _checkRole(_account, _effectiveGroupIds, "TOKEN_USER");
    }

    /**
     * @notice Loads applicable permission groups for authorization based on context
     * @dev Simulates SygFactory behavior: if calling contract is a deployed token, returns token's group IDs; otherwise returns default group
     * param _callingUser The address attempting to perform the action
     * param _functionSig The function being called
     * @param _callingContract The contract that initiated the permission check
     * @return The group IDs to use for role checking
     */
    function _loadApplicablePermissionGroups(
        address /* _callingUser */,
        bytes4 /* _functionSig */,
        address _callingContract
    ) internal view returns (uint16[] memory) {
        // Check if calling contract is a deployed token
        if (tokenInfos[_callingContract].tokenAddress != address(0)) {
            TokenInfoData memory _tokenInfo = tokenInfos[_callingContract];

            // If custom group exists, include it
            uint256 _totalGroups = _tokenInfo.groupIds.length;
            if (_tokenInfo.customGroupId != 0) {
                _totalGroups += 1;
            }

            uint16[] memory _groupIds = new uint16[](_totalGroups);
            for (uint256 _i = 0; _i < _tokenInfo.groupIds.length; _i++) {
                _groupIds[_i] = _tokenInfo.groupIds[_i];
            }

            // Add custom group if it exists
            if (_tokenInfo.customGroupId != 0) {
                _groupIds[_totalGroups - 1] = _tokenInfo.customGroupId;
            }

            return _groupIds;
        } else {
            // Not a token, use default group
            uint16[] memory _defaultGroup = new uint16[](1);
            _defaultGroup[0] = 0; // Default group
            return _defaultGroup;
        }
    }

    /* ======== TOKEN INFO FUNCTION ======== */

    function getTokenInfo(address _tokenAddress) external view returns (
        address tokenAddress,
        uint16[] memory groupIds,
        address implementationAddress,
        uint16 customGroupId
    ) {
        TokenInfoData storage _data = tokenInfos[_tokenAddress];
        return (_data.tokenAddress, _data.groupIds, _data.implementationAddress, _data.customGroupId);
    }

    /* ======== USER MANAGEMENT FUNCTIONS ======== */

    function updateRoleManager(uint16, address, bool) external {
        // Mock implementation - no-op for testing
    }

    function updateOperator(uint16, address, bool) external {
        // Mock implementation - no-op for testing
    }

    function updateSystem(uint16, address, bool) external {
        // Mock implementation - no-op for testing
    }

    function updatePauser(uint16, address, bool) external {
        // Mock implementation - no-op for testing
    }

    function updateMinterBurner(uint16 _groupId, address, bool) external view {
        // Simulate SygFactory behavior: if caller is a token, use its customGroupId
        uint16 _effectiveGroupId = _groupId;
        if (tokenInfos[msg.sender].tokenAddress != address(0)) {
            if (tokenInfos[msg.sender].customGroupId != 0) {
                _effectiveGroupId = tokenInfos[msg.sender].customGroupId;
            }
        }

        // Revert if groupId is 0
        require(_effectiveGroupId != 0, "InvalidGroupId");
    }

    function updateTokenUserManager(uint16 _groupId, address, bool) external view {
        // Simulate SygFactory behavior: if caller is a token, use its customGroupId
        uint16 _effectiveGroupId = _groupId;
        if (tokenInfos[msg.sender].tokenAddress != address(0)) {
            if (tokenInfos[msg.sender].customGroupId != 0) {
                _effectiveGroupId = tokenInfos[msg.sender].customGroupId;
            }
        }

        // Revert if groupId is 0
        require(_effectiveGroupId != 0, "InvalidGroupId");
    }

    function updateTokenUser(uint16 _groupId, address _account, bool _tokenUser) external {
        // Simulate SygFactory behavior: if caller is a token, use its customGroupId
        uint16 _effectiveGroupId = _groupId;
        if (tokenInfos[msg.sender].tokenAddress != address(0)) {
            if (tokenInfos[msg.sender].customGroupId != 0) {
                _effectiveGroupId = tokenInfos[msg.sender].customGroupId;
            }
        }

        // Revert if groupId is 0
        require(_effectiveGroupId != 0, "InvalidGroupId");

        updateTokenUserCalls[_effectiveGroupId][_account] = _tokenUser;
    }

    function blacklistTokenUser(uint16 _groupId, address _account, bool _blacklistTokenUser) external {
        // Simulate SygFactory behavior: if caller is a token, use its customGroupId
        uint16 _effectiveGroupId = _groupId;
        if (tokenInfos[msg.sender].tokenAddress != address(0)) {
            if (tokenInfos[msg.sender].customGroupId != 0) {
                _effectiveGroupId = tokenInfos[msg.sender].customGroupId;
            }
        }

        // Revert if groupId is 0
        require(_effectiveGroupId != 0, "InvalidGroupId");

        blacklistTokenUserCalls[_effectiveGroupId][_account] = _blacklistTokenUser;
    }

    /* ======== TOKEN MANAGEMENT FUNCTIONS ======== */

    address private _destroyedImplementation;

    function initialize(address, address, address, address, uint256) external {
        // Mock implementation - no-op for testing
    }

    function getSygTokenImplementation() external pure returns (address implementationAddress) {
        return address(0);
    }

    function getSygTokenDestroyedImplementation() external view returns (address) {
        return _destroyedImplementation;
    }

    function setDestroyedImplementation(address _newDestroyedImplementation) external {
        _destroyedImplementation = _newDestroyedImplementation;
    }

    function updateSygTokenImplementation(address) external {
        // Mock implementation - no-op for testing
    }

    function deployToken(string memory, string memory, uint8, string memory, uint16[] memory) external pure returns (address) {
        return address(0);
    }

    function updateTokenGroupIds(address, uint16[] memory) external {
        // Mock implementation - no-op for testing
    }

    function enableCustomGroupId(address) external {
        // Mock implementation - no-op for testing
    }

    function upgradeToken(address, bytes memory) external {
        // Mock implementation - no-op for testing
    }

    function executeTokenUpgrade(address) external {
        // Mock implementation - no-op for testing
    }

    function cancelTokenUpgrade(address) external {
        // Mock implementation - no-op for testing
    }

    function destroyToken(address) external {
        // Mock implementation - no-op for testing
    }

    /* ======== PERMISSION MANAGER FUNCTIONS ======== */

    function getUserRolesInGroup(uint16, address) external pure returns (bytes32) {
        return bytes32(0);
    }

    function doesUserHaveRole(uint16[] memory, address, uint8) external pure returns (bool) {
        return false;
    }

    function isPublicFunction(bytes4) external pure returns (bool) {
        return false;
    }

    function setPublicPermission(bytes4, bool) external {
        // Mock implementation - no-op for testing
    }

    function addUserRole(uint16, address, uint8) external {
        // Mock implementation - no-op for testing
    }

    function blacklistUserRole(uint16, address, uint8) external {
        // Mock implementation - no-op for testing
    }

    function resetUserRole(uint16, address, uint8) external {
        // Mock implementation - no-op for testing
    }

    function setRolesPermission(bytes4, uint8[] memory) external {
        // Mock implementation - no-op for testing
    }

    function resetUserRolesInGroup(uint16, address) external {
        // Mock implementation - no-op for testing
    }

    /* ======== UUPS UPGRADE FUNCTIONS ======== */

    function proxiableUUID() external pure returns (bytes32) {
        return bytes32(0);
    }

    function upgradeToAndCall(address, bytes memory) external payable {
        // Mock implementation - no-op for testing
    }

    /* ======== INITIALIZABLE FUNCTIONS ======== */

    function isInitialized() external pure returns (bool) {
        return true;
    }

    /* ======== HELPER FUNCTIONS FOR TEST SETUP ======== */

    function setTokenInfo(
        address _tokenAddress,
        uint16[] memory _groupIds,
        uint16 _customGroupId
    ) external {
        tokenInfos[_tokenAddress].tokenAddress = _tokenAddress;
        tokenInfos[_tokenAddress].groupIds = _groupIds;
        tokenInfos[_tokenAddress].customGroupId = _customGroupId;
    }

    function setRoleManager(address _account, uint16 _groupId, bool _hasRole) external {
        roleData[msg.sender][_groupId].roleManager[_account] = _hasRole;
    }

    function setOperator(address _account, uint16 _groupId, bool _hasRole) external {
        roleData[msg.sender][_groupId].operator[_account] = _hasRole;
    }

    function setSystem(address _account, uint16 _groupId, bool _hasRole) external {
        roleData[msg.sender][_groupId].system[_account] = _hasRole;
    }

    function setPauser(address _account, uint16 _groupId, bool _hasRole) external {
        roleData[msg.sender][_groupId].pauser[_account] = _hasRole;
    }

    function setMinterBurner(address _account, uint16 _groupId, bool _hasRole) external {
        roleData[msg.sender][_groupId].minterBurner[_account] = _hasRole;
    }

    function setTokenUserManager(address _account, uint16 _groupId, bool _hasRole) external {
        roleData[msg.sender][_groupId].tokenUserManager[_account] = _hasRole;
    }

    function setTokenUser(address _account, uint16 _groupId, bool _hasRole) external {
        roleData[msg.sender][_groupId].tokenUser[_account] = _hasRole;
    }

    function setToken(address _account, uint16 _groupId, bool _hasRole) external {
        roleData[msg.sender][_groupId].token[_account] = _hasRole;
    }

    mapping(address => mapping(bytes4 => mapping(uint16 => bool))) private _permissions;

    function canCall(address _caller, bytes4 _functionSig) external view returns (bool) {
        // Load applicable groups based on context (msg.sender is the token contract)
        uint16[] memory _groupIds = _loadApplicablePermissionGroups(_caller, _functionSig, msg.sender);

        // Check if caller has explicit permission set
        for (uint256 _i = 0; _i < _groupIds.length; _i++) {
            if (_permissions[_caller][_functionSig][_groupIds[_i]]) {
                return true;
            }

            // Check role-based permissions for pause/unpause
            if (_functionSig == bytes4(keccak256("pause()")) || _functionSig == bytes4(keccak256("unpause()"))) {
                if (roleData[msg.sender][_groupIds[_i]].pauser[_caller]) {
                    return true;
                }
            }

            // Check role-based permissions for mint
            if (_functionSig == bytes4(keccak256("mint(address,uint256)"))) {
                if (roleData[msg.sender][_groupIds[_i]].minterBurner[_caller]) {
                    return true;
                }
            }

            // Check role-based permissions for burn
            if (_functionSig == bytes4(keccak256("burn(address,uint256)"))) {
                if (roleData[msg.sender][_groupIds[_i]].minterBurner[_caller]) {
                    return true;
                }
            }

            // Check role-based permissions for role management functions
            if (_functionSig == bytes4(keccak256("updateMinterBurner(address,bool)")) ||
                _functionSig == bytes4(keccak256("updateTokenUserManager(address,bool)")) ||
                _functionSig == bytes4(keccak256("updateTokenUser(address,bool)")) ||
                _functionSig == bytes4(keccak256("blacklistTokenUser(address,bool)"))) {
                if (roleData[msg.sender][_groupIds[_i]].roleManager[_caller]) {
                    return true;
                }
            }

            // Check role-based permissions for operator-only functions
            if (_functionSig == bytes4(keccak256("forcedTransfer(address,address,uint256)")) ||
                _functionSig == bytes4(keccak256("updateTokenURI(string)")) ||
                _functionSig == bytes4(keccak256("updatePricefeedOracleAddress(address)")) ||
                _functionSig == bytes4(keccak256("recoverFunds(address,address,uint256)"))) {
                if (roleData[msg.sender][_groupIds[_i]].operator[_caller]) {
                    return true;
                }
            }
        }

        // Default: allow all other calls for backward compatibility (transfer, approve, transferFrom, permit)
        // This allows existing tests to work without modification
        if (_functionSig != bytes4(keccak256("pause()")) &&
            _functionSig != bytes4(keccak256("unpause()")) &&
            _functionSig != bytes4(keccak256("forcedTransfer(address,address,uint256)")) &&
            _functionSig != bytes4(keccak256("updateTokenURI(string)")) &&
            _functionSig != bytes4(keccak256("updatePricefeedOracleAddress(address)")) &&
            _functionSig != bytes4(keccak256("recoverFunds(address,address,uint256)"))) {
            return true;
        }

        return false;
    }

    function setPermission(address _caller, bytes4 _functionSig, uint16 _groupId, bool _allowed) external {
        _permissions[_caller][_functionSig][_groupId] = _allowed;
    }

    /* ======== INTERNAL FUNCTIONS ======== */

    function _checkRole(address _account, uint16[] memory _groupIds, string memory _role) internal view returns (bool) {
        for (uint256 _i = 0; _i < _groupIds.length; _i++) {
            uint16 _groupId = _groupIds[_i];

            if (keccak256(bytes(_role)) == keccak256(bytes("ROLE_MANAGER"))) {
                if (roleData[msg.sender][_groupId].roleManager[_account]) return true;
            } else if (keccak256(bytes(_role)) == keccak256(bytes("OPERATOR"))) {
                if (roleData[msg.sender][_groupId].operator[_account]) return true;
            } else if (keccak256(bytes(_role)) == keccak256(bytes("SYSTEM"))) {
                if (roleData[msg.sender][_groupId].system[_account]) return true;
            } else if (keccak256(bytes(_role)) == keccak256(bytes("PAUSER"))) {
                if (roleData[msg.sender][_groupId].pauser[_account]) return true;
            } else if (keccak256(bytes(_role)) == keccak256(bytes("MINTER_BURNER"))) {
                if (roleData[msg.sender][_groupId].minterBurner[_account]) return true;
            } else if (keccak256(bytes(_role)) == keccak256(bytes("TOKEN_USER_MANAGER"))) {
                if (roleData[msg.sender][_groupId].tokenUserManager[_account]) return true;
            } else if (keccak256(bytes(_role)) == keccak256(bytes("TOKEN"))) {
                if (roleData[msg.sender][_groupId].token[_account]) return true;
            } else if (keccak256(bytes(_role)) == keccak256(bytes("TOKEN_USER"))) {
                if (roleData[msg.sender][_groupId].tokenUser[_account]) return true;
            }
        }
        return false;
    }
}
