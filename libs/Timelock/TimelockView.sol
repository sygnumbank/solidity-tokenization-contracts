// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {TimelockCore} from "libs/Timelock/TimelockCore.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title TimelockView
 * @author SYGNUM AG - Blockchain team 3301
 * @notice View-only Timelock implementation that exposes operation details
 * @dev This contract provides read-only access to timelock operations without
 *      allowing modification. It's designed for contracts that need to query
 *      operation details but should not modify them directly.
 */
abstract contract TimelockView is TimelockCore {
    /*//////////////////////////////////////////////////////////////
                        EXTERNAL/PUBLIC VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns the details of a scheduled timelock operation
     * @param _operationId The unique ID of the scheduled operation
     * @return target The address of the contract to be called
     * @return data The calldata to be sent with the call
     * @return value The amount of Ether (in wei) to be sent with the call
     * @return eta The earliest timestamp at which the operation can be executed
     */
    function getScheduledOperationDetails(
        bytes32 _operationId
    ) public view returns (address target, bytes memory data, uint256 value, uint256 eta) {
        return _getScheduledOperationDetails(_operationId);
    }
}
