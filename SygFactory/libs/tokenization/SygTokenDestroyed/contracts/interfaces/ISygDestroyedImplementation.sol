// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title ISygDestroyedImplementation
 * @notice Interface for SygTokenDestroyed implementation
 * @dev This interface defines all external functions of a destroyed token implementation.
 *      It includes both the marker function for validation and the operational functions.
 */
interface ISygDestroyedImplementation {
    /* ======== ERRORS ======== */

    /**
     * @notice Thrown when attempting any operation on a destroyed contract
     */
    error ContractDestroyed();

    /* ======== EXTERNAL FUNCTIONS ======== */

    /**
     * @notice Recovers funds from the contract
     * @dev If _token is address(0), recovers native token (ETH), else recovers ERC20 tokens
     * @param _token The token address (zero for native)
     * @param _to The recipient address
     * @param _amount The amount to recover (in wei for native ETH, in token's smallest unit for ERC-20)
     */
    function recoverFunds(address _token, address payable _to, uint256 _amount) external;

    /**
     * @notice Marker function to identify SygTokenDestroyed implementations
     * @dev Returns true if the contract is a valid SygTokenDestroyed implementation
     * @return True if this is a SygTokenDestroyed implementation, false otherwise
     */
    function isSygTokenDestroyedImplementation() external pure returns (bool);
}
