// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title PermissionedCore
 * @notice Core permission implementation with slot storage pattern
 * @dev This contract provides the core role-based access control logic without exposing public functions.
 * Contracts inheriting from this will be able to perform role-based access control checks
 * using the requiresAuth modifier. This is the core implementation that should be inherited by contracts
 * that need custom permission logic.
 */
abstract contract PermissionedCore {
    /* ======== STATE VARIABLES ======== */
    
    /**
     * @dev PERMISSIONED_CORE_STORAGE_SLOT is a constant used to locate the PermissionedStorage struct in storage for PermissionedCore.
     * This ensures a unique storage slot for the permission manager address, minimizing collision risks with other storage variables in the contract.
     * The value is calculated as keccak256(abi.encode(uint256(keccak256("PermissionedCore.PermissionedStorage")) - 1)) & ~bytes32(uint256(0xff)).
     */
    bytes32 private constant PERMISSIONED_CORE_STORAGE_SLOT =
        0x1fa5656f3245be71aa51744436d19e5d46b909e499930c5c32c93901cab52900;

    /// @custom:storage-location erc7201:PermissionedCore.PermissionedStorage
    struct PermissionedStorage {
        address permissionManagerAddress;
    }

    /* ========== ERRORS ========== */

    error Unauthorized();

    /* ========== MODIFIERS ========== */

    /**
     * @notice Authorization modifier that delegates to the PermissionManager
     * @dev Calls _isAuthorized which makes a staticcall to the PermissionManager's canCall function
     */
    modifier requiresAuth() {
        _isAuthorized(msg.sender, msg.sig);
        _;
    }

    /* ========== INTERNAL VIEW FUNCTIONS ========== */

    /**
     * @notice Returns the address of the permission manager
     * @return The address of the permission manager
     */
    function _getPermissionManagerAddress() internal view returns (address) {
        PermissionedStorage storage $ = _getPermissionedStorage();
        return $.permissionManagerAddress;
    }

    /* ========== INTERNAL INITIALIZER ========== */

    /**
     * @notice Initializes the permission system with a permission manager
     * @dev Idempotent: Only initializes if permissionManagerAddress is not already set (default value is address(0)).
     *      This preserves existing permission manager during upgrades - new init data will not override existing value.
     * @param _permissionManagerAddress The address of the permission manager contract
     */
    function _permissioned_init(address _permissionManagerAddress) internal {
        PermissionedStorage storage $ = _getPermissionedStorage();
        if ($.permissionManagerAddress == address(0)) {
            _setPermissionManagerAddress(_permissionManagerAddress);
        }
    }

    /* ========== INTERNAL FUNCTIONS ========== */
    
    /**
     * @notice Sets the permission manager address
     * @param _permissionManagerAddress The new permission manager address
     */
    function _setPermissionManagerAddress(address _permissionManagerAddress) internal {
        PermissionedStorage storage $ = _getPermissionedStorage();
        $.permissionManagerAddress = _permissionManagerAddress;
    }
    
    /**
     * @dev Internal function to check if the caller is authorized to call a function.
     * Reverts with Unauthorized if the caller is not authorized.
     * @param _caller The address of the caller
     * @param _functionSig The function signature being called
     */
    function _isAuthorized(address _caller, bytes4 _functionSig) internal view {
        // Call the canCall function on the permissionManagerAddress contract
        (bool _success, bytes memory _result) = _getPermissionManagerAddress().staticcall(
            abi.encodeWithSignature("canCall(address,bytes4)", _caller, _functionSig)
        );

        if (!_success || !abi.decode(_result, (bool))) {
            revert Unauthorized();
        }
    }

    /* ======== PRIVATE VIEW/PURE FUNCTIONS ======== */

    /**
     * @notice Retrieves the PermissionedStorage struct from the storage slot
     * @dev Returns the PermissionedStorage struct
     */
    function _getPermissionedStorage()
        private
        pure
        returns (PermissionedStorage storage $)
    {
        // Use assembly to simply slot the storage location into a variable
        // solhint-disable-next-line no-inline-assembly
        assembly {
            $.slot := PERMISSIONED_CORE_STORAGE_SLOT
        }
    }
}
