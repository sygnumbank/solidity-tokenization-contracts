// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {PermissionedCore} from "libs/Permissioned/PermissionedCore.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title PermissionedView
 * @author SYGNUM AG - Blockchain team 3301
 * @notice View-only Permissioned implementation that exposes permission manager address
 * @dev This contract provides read-only access to permission manager state without
 *      allowing modification. It's designed for contracts that need to query the
 *      permission manager but should not modify it directly.
 */
abstract contract PermissionedView is PermissionedCore {
    /*//////////////////////////////////////////////////////////////
                        EXTERNAL/PUBLIC VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns the address of the permission manager contract
     * @return The address of the permission manager, or zero address if not set
     */
    function getPermissionManagerAddress() public view returns (address) {
        return _getPermissionManagerAddress();
    }
}
