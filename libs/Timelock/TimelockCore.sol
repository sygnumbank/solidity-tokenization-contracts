// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title TimelockCore
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Core timelock implementation with slot storage pattern
 * @dev This abstract contract provides the core timelock functionality with only internal functions.
 * It uses the slot storage pattern for better encapsulation and storage conflict avoidance.
 */
abstract contract TimelockCore {
    /* ======== State variables ======== */
    /** @notice TIMELOCK_CORE_STORAGE_SLOT is a constant used to locate the TimelockStorage struct in storage.
     * This ensures a unique storage slot, minimizing collision risks with other storage variables in the contract.
     * It's calculated as keccak256(abi.encode(uint256(keccak256("TimelockCore.TimelockStorage")) - 1)) & ~bytes32(uint256(0xff)).
     */
    bytes32 private constant TIMELOCK_CORE_STORAGE_SLOT =
        0x1626844f871e5080d673ecb96ea8a32c7bdf671ea137282b2886cd9d0fd9a700;

    struct Operation {
        address target;
        uint256 value;
        bytes data;
        uint256 eta;
    }

    /// @custom:storage-location erc7201:TimelockCore.TimelockStorage
    struct TimelockStorage {
        // @notice operationCounter is incremented for each new operation to ensure unique IDs
        uint256 operationCounter;
        // @notice timelock maps the operation ID to the timestamp when it can be executed.
        mapping(bytes32 operationId => uint256 eta) timelock;
        mapping(bytes32 operationId => Operation operation) scheduledOperations;
    }

    /* ======== Custom Errors ======== */
    error InvalidTimestamp();
    error TimelockNotReached();
    error TimelockDoesNotExist();
    error TimeLockAlreadyExist();
    error InsufficientFunds(uint256 given, uint256 expected);
    error OperationExecutionFailed(bytes32 operationId);

    /* ======== Events ======== */
    /**
     * @notice Emitted when an operation is scheduled.
     * @param operationId The unique ID of the operation.
     * @param target The address of the contract to call.
     * @param value The amount of Ether (in wei) to send with the call.
     * @param data The data to send with the call (ABI-encoded function arguments).
     * @param eta The timestamp (in seconds since Unix epoch) after which the operation can be executed.
     */
    event Queued(
        bytes32 indexed operationId,
        address target,
        uint256 value,
        bytes data,
        uint256 eta
    );

    /**
     * @notice Emitted when an operation is executed.
     * @param operationId The unique ID of the operation.
     * @param target The address of the contract that was called.
     * @param value The amount of Ether (in wei) that was sent with the call.
     * @param data The data that was sent with the call.
     * @param timestamp The timestamp (in seconds since Unix epoch) when the operation is executed.
     */
    event Executed(
        bytes32 indexed operationId,
        address target,
        uint256 value,
        bytes data,
        uint256 timestamp
    );

    /**
     * @notice Emitted when an operation is cancelled.
     * @param operationId The unique ID of the operation.
     */
    event Canceled(bytes32 indexed operationId);

    /* ======== Internal View/Pure Functions ======== */

    /**
     * @notice Returns the details of a scheduled timelock operation.
     * @dev Retrieves the target address, calldata, value, and ETA for a given operation ID.
     *      This function allows internal callers to inspect the parameters of a scheduled operation
     *      before it is executed or cancelled.
     * @param _operationId The unique ID of the scheduled operation.
     * @return target The address of the contract to be called.
     * @return data The calldata to be sent with the call.
     * @return value The amount of Ether (in wei) to be sent with the call.
     * @return eta The earliest timestamp at which the operation can be executed.
     */
    function _getScheduledOperationDetails(
        bytes32 _operationId
    )
        internal
        view
        returns (address target, bytes memory data, uint256 value, uint256 eta)
    {
        TimelockStorage storage $ = _getTimelockStorage();
        Operation memory _op = $.scheduledOperations[_operationId];
        return (_op.target, _op.data, _op.value, _op.eta);
    }

    /**
     * @notice Checks if a timelock operation is valid and ready for execution.
     * @dev Reverts if the operation does not exist or if the required timelock delay has not yet passed.
     * @param _operationId The unique ID of the operation to validate.
     * @custom:reverts TimelockDoesNotExist if the operation is not scheduled.
     * @custom:reverts TimelockNotReached if the timelock delay has not yet elapsed.
     */
    function _isExecutableOperation(bytes32 _operationId) internal view {
        TimelockStorage storage $ = _getTimelockStorage();
        uint256 _eta = $.timelock[_operationId];
        if (_eta == 0) revert TimelockDoesNotExist();
        if (_getBlockTimestamp() < _eta) revert TimelockNotReached();
    }

    /* ======== Internal State-Changing Functions ======== */
    /**
     * @notice Executes a timelock operation.
     * @param _operationId The unique ID of the operation to execute.
     */
    function _executeScheduledOperation(bytes32 _operationId) internal {
        _isExecutableOperation(_operationId);
        TimelockStorage storage $ = _getTimelockStorage();

        Operation memory _op = $.scheduledOperations[_operationId];
        address _target = _op.target;
        uint256 _value = _op.value;
        bytes memory _data = _op.data;

        if (address(this).balance < _value) {
            revert InsufficientFunds(_value, address(this).balance);
        }

        // Remove the operation details and timelock details from storage BEFORE the external call
        // to prevent reentrancy attacks (Checks-Effects-Interactions pattern)
        delete $.timelock[_operationId];
        delete $.scheduledOperations[_operationId];

        // Call the target contract and handle the return value
        // Note: You cannot call internal functions of other contracts using .call, delegatecall, or similar low-level calls.
        // Internal functions are not part of the contract's ABI and are only accessible within the contract itself or its derived contracts.
        // The following line can only call public or external functions:
        (bool _success, ) = _target.call{value: _value}(_data);

        if (!_success) {
            revert OperationExecutionFailed(_operationId);
        }

        emit Executed(
            _operationId,
            _target,
            _value,
            _data,
            _getBlockTimestamp()
        );
    }

    /**
     * @notice Schedules an operation to be executed after a delay.
     * @param _target The address of the contract to call.
     * @param _data The _data to send with the call (ABI-encoded function arguments).
     * @param _eta The timestamp (in seconds since Unix epoch) after which the operation can be executed.
     * @return operationId The unique ID of the timelock operation.
     */
    function _scheduleOperation(
        address _target,
        bytes memory _data,
        uint256 _eta
    ) internal returns (bytes32 operationId) {
        if (_getBlockTimestamp() >= _eta) {
            revert InvalidTimestamp();
        }
        TimelockStorage storage $ = _getTimelockStorage();
        uint256 _value = msg.value;

        // Generate unique operation ID from counter (starts at 1 to avoid bytes32(0))
        $.operationCounter++;
        operationId = bytes32($.operationCounter);

        $.timelock[operationId] = _eta;
        $.scheduledOperations[operationId] = Operation({
            target: _target,
            value: _value,
            data: _data,
            eta: _eta
        });

        // Emit the Queued event with the operation details
        emit Queued(
            operationId,
            _target,
            _value,
            _data,
            _eta
        );
    }

    /**
     * @notice Cancels a timelock operation.
     * @param _operationId The unique ID of the operation to cancel.
     */
    function _cancelScheduledOperation(bytes32 _operationId) internal {
        TimelockStorage storage $ = _getTimelockStorage();
        if ($.timelock[_operationId] != 0) {
            // Remove the scheduled time
            delete $.timelock[_operationId];
            // Remove the operation details
            delete $.scheduledOperations[_operationId];

            emit Canceled(_operationId);
        }
    }

    /* ======== Private View/Pure Functions ======== */
    /**
     * @notice Retrieves the TimelockStorage struct from the storage slot.
     * @dev Returns the TimelockStorage struct.
     */
    function _getTimelockStorage()
        private
        pure
        returns (TimelockStorage storage $)
    {
        // Use assembly to simply slot the storage location into a variable
        // solhint-disable-next-line no-inline-assembly
        assembly {
            $.slot := TIMELOCK_CORE_STORAGE_SLOT
        }
    }

    /**
     * Used to avoid multiple lines of solhint directives in a single line for better readability.
     * @dev Returns the current block timestamp.
     */
    function _getBlockTimestamp() private view returns (uint256) {
        // solhint-disable-next-line not-rely-on-time
        return block.timestamp;
    }
}
