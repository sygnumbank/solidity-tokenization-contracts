// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {IERC1822Proxiable} from './interface/IERC1822.sol';

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title UUPSNotUpgradeable
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Minimal base contract for UUPS-compatible implementations that should not be upgradeable
 * @dev Provides only the minimum required functionality to be used as a UUPS implementation
 *      without any upgrade capability. This makes the non-upgradeable nature explicit.
 */
abstract contract UUPSNotUpgradeable is IERC1822Proxiable {
    /* ======== State Variables ======== */
    /**
     * @dev `__self` is an immutable variable that stores the address of the contract instance.
     * It is used to differentiate between direct calls and calls through the proxy.
     */
    address private immutable __self = address(this);

    /* ======== State Variables ======== */
    /// @dev ERC-1967 implementation slot: keccak256('eip1967.proxy.implementation') - 1
    bytes32 private constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    /* ======== Custom Errors ======== */
    error UUPSUnauthorizedCallContext();

    /* ======== External/Public View Functions ======== */
    /**
     * @notice Returns the storage slot used by the implementation.
     * @dev Reverts if called through a proxy to prevent bricking.
     *      Returns the ERC-1967 implementation slot: keccak256('eip1967.proxy.implementation') - 1
     * @return bytes32 The storage slot used by the implementation.
     */
    function proxiableUUID() external view returns (bytes32) {
        if (address(this) != __self) {
            revert UUPSUnauthorizedCallContext();
        }
        return IMPLEMENTATION_SLOT;
    }

    /**
     * @notice Returns the current implementation address
     * @dev Reads from the ERC-1967 implementation slot.
     *      This allows external contracts (like SygFactory) to query the implementation
     *      even after a token has been destroyed.
     * @return The address of the current implementation contract
     */
    function getImplementation() external view returns (address) {
        address _implementation;
        // solhint-disable-next-line no-inline-assembly
        assembly {
            _implementation := sload(IMPLEMENTATION_SLOT)
        }
        return _implementation;
    }
}
