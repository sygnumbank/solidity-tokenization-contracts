// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {InitializableCore} from "libs/Initializable/InitializableCore.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title InitializableView
 * @author SYGNUM AG - Blockchain team 3301
 * @notice View-only Initializable implementation that exposes initialization status
 * @dev This contract provides read-only access to initialization state without
 *      allowing initialization modifications. It's designed for contracts that need
 *      to query initialization status but should not modify state directly.
 */
abstract contract InitializableView is InitializableCore {
    /*//////////////////////////////////////////////////////////////
                        EXTERNAL/PUBLIC VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns the initialization status of the contract
     * @return Whether the contract has been initialized
     */
    function isInitialized() public view returns (bool) {
        return _isInitialized();
    }
}
