// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {IERC1967} from './interface/IERC1967.sol';
import {IERC1822Proxiable} from './interface/IERC1822.sol';

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title UUPSUtils
 * @notice Provides utility functions for UUPS proxies, including implementation retrieval, upgrade execution, and safety checks.
 * @dev This library offers a collection of functions designed to simplify the implementation of UUPS (Universal Upgradeable Proxy Standard) proxies.
 */
library UUPSUtils {
    /* ======== Custom Errors ======== */
    error ERC1967InvalidImplementation(address implementation);
    error ERC1967NonPayable();
    error FailedCall();

    /* ======== Constants ======== */
    /** @dev Storage slot for the implementation address (EIP-1967 standard).   
     * bytes32(uint256(keccak256('eip1967.proxy.implementation')) - 1)
     */
    bytes32 internal constant IMPLEMENTATION_SLOT =
        0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    /** @dev The address of the current implementation. */
    function getImplementation()
        internal
        view
        returns (address implementation)
    {
        // Load the implementation address from the ERC-1967 slot.
        // solhint-disable-next-line no-inline-assembly
        assembly ('memory-safe') {
            implementation := sload(IMPLEMENTATION_SLOT)
        }
    }

    /**
     * @notice Upgrades the implementation and optionally performs a setup call.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data Optional initialization calldata to delegatecall to the new implementation.
     */
    function upgradeToAndCall(
        address _newImplementation,
        bytes memory _data
    ) internal {
        _setImplementation(_newImplementation);
        emit IERC1967.Upgraded(_newImplementation);

        if (_data.length > 0) {
            _safeFunctionDelegateCall(_newImplementation, _data);
        } else {
            _checkNonPayable();
        }
    }

    /** @notice Reverts if msg.value is not zero. */
    function _checkNonPayable() private {
        if (msg.value > 0) {
            revert ERC1967NonPayable();
        }
    }

    /**
     * @notice Stores a new address in the ERC-1967 implementation slot.
     * @param _newImplementation The address to store as the new implementation.
     */
    function _setImplementation(address _newImplementation) private {
        _checkValidImplementation(_newImplementation);

        // solhint-disable-next-line no-inline-assembly
        assembly ('memory-safe') {
            sstore(IMPLEMENTATION_SLOT, _newImplementation)
        }
    }

    /**
     * @dev Ensures the function is not called through delegatecall.
     * @notice This function checks that the provided address is a valid UUPS implementation contract by verifying its proxiableUUID.
     * It reverts with `UUPSUtils.ERC1967InvalidImplementation` if the provided address is not a valid implementation.
     * @param _newImplementation The address of the new implementation contract.
     */
    function _checkValidImplementation(address _newImplementation) private view {
        // Implementation address must contain code (this also covers address(0))
        if (_newImplementation.code.length == 0) {
            revert ERC1967InvalidImplementation(_newImplementation);
        }
        // Check that the new implementation exposes the proxiableUUID function and that it returns the expected value.
        try IERC1822Proxiable(_newImplementation).proxiableUUID() returns (
            bytes32 slot
        ) {
            if (slot != IMPLEMENTATION_SLOT) {
                revert ERC1967InvalidImplementation(_newImplementation);
            }
        } catch {
            revert ERC1967InvalidImplementation(_newImplementation);
        }
    }

    /**
     * @notice Performs a delegatecall to the target address with the given data and verifies the result.
     * @param _target The address to delegatecall to.
     * @param _data The data to send with the delegatecall.
     * @return _returndata The data returned by the delegatecall.
     * @dev Bubbles up revert reasons or custom errors if the call fails.
     */
    function _safeFunctionDelegateCall(
        address _target,
        bytes memory _data
    ) private returns (bytes memory) {
        // low level call is validate to prevent low-level call reentrancy or other low-level call errors
        // solhint-disable-next-line avoid-low-level-calls
        (bool _success, bytes memory _returndata) = _target.delegatecall(_data);

        if (!_success) {
            if (_returndata.length > 0) {
                // solhint-disable-next-line no-inline-assembly
                assembly ('memory-safe') {
                    let returndata_size := mload(_returndata)
                    revert(add(32, _returndata), returndata_size)
                }
            }
            revert FailedCall();
        }

        return _returndata;
    }
}
