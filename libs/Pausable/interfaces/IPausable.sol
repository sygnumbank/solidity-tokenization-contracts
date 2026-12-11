// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title IPausable
 * @notice Interface for pausable functionality
 * @dev Defines the external interface for contracts that can be paused and unpaused
 */
interface IPausable {
    /* ======== VIEW FUNCTIONS ======== */

    /**
     * @notice Returns whether the contract is paused
     * @return True if the contract is paused, false otherwise
     */
    function isPaused() external view returns (bool);

    /* ======== STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Pauses the contract
     * @dev Only callable by authorized accounts (e.g., pausers)
     */
    function pause() external;

    /**
     * @notice Unpauses the contract
     * @dev Only callable by authorized accounts (e.g., pausers)
     */
    function unpause() external;
}