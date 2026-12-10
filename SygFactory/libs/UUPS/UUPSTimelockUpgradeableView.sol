// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {UUPSTimelockUpgradeableCore} from './UUPSTimelockUpgradeableCore.sol';
import {UUPSUtils} from './UUPSUtils.sol';
import {IUUPSAsynchronousUpgradeable} from './interface/IUUPSAsynchronousUpgradeable.sol';

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title UUPSTimelockUpgradeableView
 * @author SYGNUM AG - Blockchain team 3301
 * @notice View-only UUPS Timelock upgrade implementation that exposes view functions
 * @dev This contract provides read-only access to UUPS Timelock upgrade state without
 *      allowing upgrade modifications. It's designed for contracts that need to query
 *      upgrade and timelock information but should not perform upgrades directly.
 *      Note: This implementation is independent of UUPSUpgradeableView due to Core
 *      layer inheritance differences (UUPSTimelockUpgradeableCore inherits from both
 *      UUPSUpgradeableCore and Timelock).
 */
abstract contract UUPSTimelockUpgradeableView is UUPSTimelockUpgradeableCore, IUUPSAsynchronousUpgradeable {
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
