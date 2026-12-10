// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title IUUPSSynchronousUpgradeable
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Interface for synchronous UUPS upgrades that complete immediately
 * @dev Contracts implementing this interface perform upgrades synchronously,
 *      meaning the implementation is changed immediately when upgradeToAndCall is called.
 *      This is the classic UUPS upgrade pattern without any delay mechanism.
 */
interface IUUPSSynchronousUpgradeable {
    /**
     * @notice Upgrades the implementation and optionally executes a function call
     * @dev The upgrade happens immediately when this function is called
     * @param _newImplementation The address of the new implementation contract
     * @param _data Optional calldata to execute after the upgrade
     */
    function upgradeToAndCall(address _newImplementation, bytes memory _data) external;

    /**
     * @notice Returns the current implementation address
     * @dev Returns the address stored in the ERC-1967 implementation slot
     * @return The address of the current implementation contract
     */
    function getImplementation() external view returns (address);
}
