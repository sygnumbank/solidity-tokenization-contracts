// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {UUPSUpgradeableCore} from './UUPSUpgradeableCore.sol';
import {UUPSUtils} from './UUPSUtils.sol';
import {IUUPSSynchronousUpgradeable} from './interface/IUUPSSynchronousUpgradeable.sol';

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title UUPSUpgradeableView
 * @author SYGNUM AG - Blockchain team 3301
 * @notice View-only UUPS upgrade implementation that exposes view functions
 * @dev This contract provides read-only access to UUPS upgrade state without
 *      allowing upgrade modifications. It's designed for contracts that need
 *      to query upgrade information but should not perform upgrades directly.
 */
abstract contract UUPSUpgradeableView is UUPSUpgradeableCore, IUUPSSynchronousUpgradeable {
    /*//////////////////////////////////////////////////////////////
                        EXTERNAL/PUBLIC VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns the storage slot used by the implementation
     * @dev Reverts if called through a proxy to prevent bricking
     * @return The storage slot used by the implementation
     */
    function proxiableUUID() external view notDelegated returns (bytes32) {
        return _proxiableUUID();
    }

    /**
     * @notice Returns the current implementation address
     * @dev Returns the address stored in the ERC-1967 implementation slot
     * @return The address of the current implementation contract
     */
    function getImplementation() external view returns (address) {
        return UUPSUtils.getImplementation();
    }
}
