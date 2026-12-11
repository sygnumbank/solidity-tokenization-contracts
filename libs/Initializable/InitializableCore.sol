// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title InitializableCore
 * @notice Core implementation of initialization functionality with slot storage pattern
 * @dev This contract provides the core initialization logic without exposing public functions.
 * It uses a storage slot to track initialization status, minimizing gas costs and avoiding storage collisions.
 * This is the core implementation that should be inherited by contracts that need custom initialization logic.
 */
abstract contract InitializableCore {
    /* ======== Custom Errors ======== */
    error InvalidInitialization();

    /* ======== Events ======== */
    event Initialized();

    /* ======== State variables ======== */
    /**
     * @dev INITIALIZED_CORE_STORAGE_SLOT is a constant used to locate the initialization status in storage for InitializableCore.
     * This ensures a unique storage slot for the initialized flag, minimizing collision risks with other storage variables in the contract.
     * The value is calculated as keccak256(abi.encode(uint256(keccak256("InitializableCore.InitializedStorage")) - 1)) & ~bytes32(uint256(0xff)).
     * @custom:storage-location erc7201:InitializableCore.InitializedStorage
     */
    bytes32 private constant INITIALIZED_CORE_STORAGE_SLOT =
        0x112dd7b7d700a9bfd03edf4d4ce6f92b1f5f1a2fd81fde871f4db11384aa0b00;

    /* ======== Modifiers ======== */
    /// @notice Ensures the initializer function can only be called once.
    modifier initializer() {
        if (_isInitialized()) {
            revert InvalidInitialization();
        }
        _setInitialized();
        _;
    }

    /* ======== Internal Pure/View Functions ======== */
    /// @notice Checks if the contract has been initialized.
    /// @return value True if the contract has been initialized, false otherwise.
    function _isInitialized() internal view returns (bool value) {
        // solhint-disable-next-line no-inline-assembly
        assembly ('memory-safe') {
            value := sload(INITIALIZED_CORE_STORAGE_SLOT)
        }
    }

    /* ======== Internal/Private Storage Manipulation Functions ======== */
    /// @notice Sets the initialized state of the contract.
    /// @dev Uses assembly for gas efficiency when writing to the storage slot.
    function _setInitialized() internal {
        // solhint-disable-next-line no-inline-assembly
        assembly ('memory-safe') {
            sstore(INITIALIZED_CORE_STORAGE_SLOT, 1)
        }
        emit Initialized();
    }

    /// @notice Resets the initialized state of the contract.
    function _resetInitialized() internal {
        // solhint-disable-next-line no-inline-assembly
        assembly ('memory-safe') {
            sstore(INITIALIZED_CORE_STORAGE_SLOT, 0)
        }
    }
}
