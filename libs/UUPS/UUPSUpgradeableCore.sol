// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {IERC1822Proxiable} from './interface/IERC1822.sol';
import {UUPSUtils} from './UUPSUtils.sol';

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title UUPSUpgradeableCore
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Core UUPS upgradeability implementation with only internal functions
 * @dev Provides upgradeability logic for UUPS proxies, including initialization and upgrade authorization.
 * Combines initialization and UUPS upgrade logic for use behind an ERC1967Proxy.
 * UUPS (Universal Upgradeable Proxy Standard) is a proxy pattern where the upgrade logic resides in the implementation contract itself,
 * rather than in the proxy. This contract provides the base functionality for UUPS upgradeability, including checks to ensure
 * that upgrades are authorized and that the implementation contract is valid.
 */
abstract contract UUPSUpgradeableCore is IERC1822Proxiable {
    /* ======== State Variables ======== */
    /**
     * @dev `__self` is an immutable state variable that stores the address of the contract instance.
     * It is used to differentiate between direct calls to the implementation contract and calls through the proxy.
     * This is crucial for security checks to prevent unauthorized access to upgrade functions.
     * By storing the contract's own address, we can determine if a call is being made directly to the implementation
     * or through the proxy, which is essential for enforcing access control and preventing unauthorized upgrades.
     */
    address private immutable __self = address(this);

    /* ======== Modifiers ======== */
    /**
     * @dev Restricts function to only be called through a proxy.
     * @notice This modifier checks that the function is being called via a delegate call through a proxy contract.
     * It prevents direct calls to the implementation contract, ensuring that all calls go through the proxy.
     */
    modifier onlyProxy() {
        _checkProxy();
        _;
    }

    /**
     * @dev Restricts function to only be called directly, not via delegatecall.
     * @notice This modifier ensures that the function is called directly on the implementation contract,
     * not through a delegate call. This is used to protect functions that should only be called by the implementation itself.
     */
    modifier notDelegated() {
        _checkNotDelegated();
        _;
    }

    /* ======== Custom Errors ======== */
    error UUPSUnauthorizedCallContext();

    /* ======== Internal View/Pure Functions ======== */

    /**
     * @notice Returns the storage slot used by the implementation.
     * @dev Internal version for core functionality.
     * @return bytes32 The storage slot used by the implementation.
     */
    function _proxiableUUID() internal view returns (bytes32) {
        _checkNotDelegated();
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }

    /**
     * @dev Ensures the function is called through a proxy with the correct implementation.
     * @notice This function checks that the contract is being called via a delegate call through a proxy contract
     * and that the implementation address matches the current contract address.
     * It reverts with `UUPSUnauthorizedCallContext` if the conditions are not met.
     */
    function _checkProxy() internal view {
        // If the address of `this` is equal to `__self`, it means the contract is being called directly, not through a proxy.
        // Additionally, it verifies that the implementation address stored in the UUPSUtils matches the current contract address.
        if (
            address(this) == __self || UUPSUtils.getImplementation() != __self
        ) {
            revert UUPSUnauthorizedCallContext();
        }
    }

    /**
     * @dev Ensures the function is not called through delegatecall.
     * @notice This function checks that the contract is being called directly and not through a delegate call.
     * It reverts with `UUPSUnauthorizedCallContext` if the contract is being called through a delegate call.
     */
    function _checkNotDelegated() internal view {
        // If the address of `this` is not equal to `__self`, it means the contract is being called through a delegate call.
        if (address(this) != __self) {
            revert UUPSUnauthorizedCallContext();
        }
    }

    /* ======== Internal State-Changing Functions ======== */

    /**
     * @notice Upgrades the implementation and optionally executes a function call.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data Optional memory to execute after the upgrade.
     */
    function _upgradeToAndCall(
        address _newImplementation,
        bytes memory _data
    ) internal {
        _checkProxy();
        _authorizeUpgrade(_newImplementation, _data);
        _triggerUpgrade(_newImplementation, _data);
    }

    /**
     * @notice Must be overridden to include access restriction to the upgrade mechanism.
     * validates the _newImplementation address and _data to perform any necessary checks on the input data
     * @param _newImplementation The address of the new implementation contract.
     * @param _data Optional memory to execute after the upgrade.
     */
    function _authorizeUpgrade(address _newImplementation,bytes memory _data) internal view virtual;

    /**
     * @dev Executes the upgrade.
     * @notice This function is responsible for performing the actual upgrade of the contract.
     * It calls the `_upgradeToAndCallUUPS` function to switch to the new implementation.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data The _data to be passed to the new implementation contract.
     */
    function _triggerUpgrade(
        address _newImplementation,
        bytes memory _data
    ) internal virtual {
        _upgradeToAndCallUUPS(_newImplementation, _data);
    }

    /**
     * @dev Performs an implementation upgrade with a security check for UUPS proxies and optional setup call.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data Optional memory to execute after the upgrade.
     */
    function _upgradeToAndCallUUPS(
        address _newImplementation,
        bytes memory _data
    ) internal {
        _preUpgradeToAndCallUUPS(_newImplementation, _data);
        UUPSUtils.upgradeToAndCall(_newImplementation, _data);
        _postUpgradeToAndCallUUPS(_newImplementation, _data);
    }

    /**
     * @notice Hook that is called before an upgrade is executed.
     * @dev Can be overridden by derived contracts to implement custom logic before the upgrade is executed.
     *      If the contract inherits from Initializable. Override this method to calls _resetInitialized().
     * @param _newImplementation The address of the new implementation contract.
     * @param _data The data that was passed during the upgrade.
     */
    function _preUpgradeToAndCallUUPS(address _newImplementation, bytes memory _data) internal virtual {}

    /**
     * @notice Hook that is called after an upgrade is executed.
     * @dev Can be overridden by derived contracts to implement custom logic after the upgrade is executed.
     *      For example, to check that the contract is properly initialized after the upgrade.
     *      If the contract inherits from Initializable, this can be used to verify that isInitialized() returns true
     *      when initialization data is required.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data The data that was passed during the upgrade.
     */
    function _postUpgradeToAndCallUUPS(address _newImplementation, bytes memory _data) internal virtual {}
}
