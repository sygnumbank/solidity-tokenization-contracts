// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {UUPSUtils} from 'libs/UUPS/UUPSUtils.sol';

/// @title UUPSProxy
/// @notice Upgradeable proxy contract following the ERC-1967 and UUPS standards.
/// @dev Stores the implementation address in a specific storage slot to avoid conflicts with the implementation's storage layout.
/**
 * @custom:security-contact blockchain@sygnum.com
 */
contract UUPSProxy {

    /* ======== Constructor ======== */
    /// @notice Initializes the proxy with an initial implementation and optional setup call.
    /// @param _implAddress The address of the initial implementation contract.
    /// @param _data Optional initialization calldata to delegatecall to the implementation.
    constructor(address _implAddress, bytes memory _data) payable {
        UUPSUtils.upgradeToAndCall(_implAddress, _data);
    }

    /* ======== External/Public Functions ======== */
    /// @dev Fallback function that delegates calls to the address returned by `_implementation()`.
    /// Will run if no other function in the contract matches the call data.
    fallback() external payable {
        _delegate(_implementation());
    }

    /* ======== Internal  Functions ======== */
    /// @notice Returns the current implementation address used by the proxy.
    /// @return address of the current implementation contract.
    function _implementation() internal view returns (address) {
        return UUPSUtils.getImplementation();
    }

    /// @dev Delegates the current call to `_implementation`.
    /// Copies calldata, performs delegatecall, and returns or reverts with the returned data.
    /// @param _implAddress The address of the contract to delegatecall to.
    function _delegate(address _implAddress) internal {
        // Use assembly to copy calldata and delegatecall in a simplest way.
        // The assembly code performs the following actions:
        // 1. Copies the calldata from the current environment to memory.
        // 2. Performs a delegatecall to the implementation contract.
        // 3. Copies the return data from the delegatecall to memory.
        // 4. Returns or reverts based on the success of the delegatecall.
        // solhint-disable-next-line no-inline-assembly
        assembly {
            calldatacopy(0, 0, calldatasize())
            let result := delegatecall(
                gas(),
                _implAddress,
                0,
                calldatasize(),
                0,
                0
            )
            returndatacopy(0, 0, returndatasize())
            switch result
            case 0 {
                revert(0, returndatasize())
            }
            default {
                return(0, returndatasize())
            }
        }
    }
}
