// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title PausableCore
 * @notice Core pausing implementation with slot storage pattern
 * @dev This contract provides the core pausing logic without any authorization assumptions.
 * Contracts inheriting from this will be able to pause and unpause functionality
 * using the whenNotPaused and whenPaused modifiers. This is the core implementation
 * that should be inherited by contracts that need pausing functionality.
 */
abstract contract PausableCore {
    /* ======== STATE VARIABLES ======== */

    /**
     * @dev PAUSABLE_CORE_STORAGE_SLOT is a constant used to locate the PausableStorage struct in storage for PausableCore.
     * This ensures a unique storage slot for the paused state, minimizing collision risks with other storage variables in the contract.
     * The value is calculated as keccak256(abi.encode(uint256(keccak256("PausableCore.PausableStorage")) - 1)) & ~bytes32(uint256(0xff)).
     */
    bytes32 private constant PAUSABLE_CORE_STORAGE_SLOT =
        0xfedd7b171e5aaf71411eb61c81513b977191128c387240284b4edb396fcbdb00;

    /// @custom:storage-location erc7201:PausableCore.PausableStorage
    struct PausableStorage {
        bool paused;
    }

    /* ========== ERRORS ========== */

    error ContractPaused();
    error ContractNotPaused();

    /* ========== EVENTS ========== */

    event Paused();
    event Unpaused();

    /* ========== INTERNAL VIEW FUNCTIONS ========== */

    /**
     * @notice Returns the current pause state
     * @return True if the contract is paused, false otherwise
     */
    function _isPaused() internal view returns (bool) {
        PausableStorage storage $ = _getPausableStorage();
        return $.paused;
    }

    /* ========== MODIFIERS ========== */

    /**
     * @notice Modifier to make a function callable only when the contract is not paused
     * @dev Reverts with ContractPaused if the contract is paused
     */
    modifier whenNotPaused() {
        if (_isPaused()) {
            revert ContractPaused();
        }
        _;
    }

    /**
     * @notice Modifier to make a function callable only when the contract is paused
     * @dev Reverts with ContractNotPaused if the contract is not paused
     */
    modifier whenPaused() {
        if (!_isPaused()) {
            revert ContractNotPaused();
        }
        _;
    }

    /* ========== INTERNAL STATE-CHANGING FUNCTIONS ========== */

    /**
     * @notice Pauses the contract
     * @dev Sets the paused state to true and emits a Paused event
     */
    function _pause() internal whenNotPaused {
        PausableStorage storage $ = _getPausableStorage();
        $.paused = true;
        emit Paused();
    }

    /**
     * @notice Unpauses the contract
     * @dev Sets the paused state to false and emits an Unpaused event
     */
    function _unpause() internal whenPaused {
        PausableStorage storage $ = _getPausableStorage();
        $.paused = false;
        emit Unpaused();
    }

    /* ======== PRIVATE VIEW/PURE FUNCTIONS ======== */

    /**
     * @notice Retrieves the PausableStorage struct from the storage slot
     * @dev Returns the PausableStorage struct
     */
    function _getPausableStorage()
        private
        pure
        returns (PausableStorage storage $)
    {
        // Use assembly to simply slot the storage location into a variable
        // solhint-disable-next-line no-inline-assembly
        assembly {
            $.slot := PAUSABLE_CORE_STORAGE_SLOT
        }
    }
}
