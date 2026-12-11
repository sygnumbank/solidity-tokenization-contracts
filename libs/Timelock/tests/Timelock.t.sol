// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {Timelock} from "../Timelock.sol";
import {TimelockCore} from "../TimelockCore.sol";

/// @title MockTimelock
/// @notice Minimal mock for testing Timelock contract
contract MockTimelock is Timelock {
    uint256 value;

    function execute(bytes32 operationId) public {
        _executeScheduledOperation(operationId);
    }

    function executeWithValue(bytes32 operationId) public payable {
        payable(msg.sender).transfer(msg.value / 2);
        _executeScheduledOperation(operationId);
    }

    function cancel(bytes32 operationId) public {
        _cancelScheduledOperation(operationId);
    }

    function setValue(uint256 _value) public payable {
        value = _value;
    }

    function queueWithParameters(
        address _target,
        bytes memory _data,
        uint256 _eta
    ) public payable {
        _scheduleOperation(_target, _data, _eta);
    }

    function queue(
        address _target,
        bytes memory _data,
        uint256 _eta
    ) public payable returns (bytes32) {
        return _scheduleOperation(_target, _data, _eta);
    }

    function transferOut(uint256 _value) public payable {
        payable(msg.sender).transfer(_value);
    }
}

/// @title TimelockTest
/// @notice Foundry test suite for Timelock contract
contract TimelockTest is Test {
    // --- State variables (sorted alphabetically) ---
    bytes public data;
    uint256 public eta;
    MockTimelock public timelock;
    address public target;
    bytes32 public operationId;
    bytes32 public operationIdWithTransferValue;
    uint256 public updatingValue = 42;
    uint256 public value = 0;
    uint256 public transferValue = 1 ether;
    uint256 public executeFunctionTransferValue = 100000000;

    // --- Setup ---

    /// @notice Deploys contracts and initializes variables for each test
    function setUp() public {
        timelock = new MockTimelock();
        target = address(timelock);
        eta = block.timestamp + 2 hours;
        data = abi.encodeWithSignature("setValue(uint256)", updatingValue);
    }

    // --- Helpers ---

    function _queueDefault() internal returns (bytes32) {
        return timelock.queue{value: value}(target, data, eta);
    }

    function _queueWithTransferValue() internal returns (bytes32) {
        return timelock.queue{value: transferValue}(target, data, eta);
    }

    // --- Queueing Tests ---

    /// @notice Returns correct details for a scheduled operation
    function test_GetScheduledOperationDetails_ReturnsCorrectValues() public {
        operationId = _queueDefault();
        (address retTarget, bytes memory retData, uint256 retValue, uint256 retEta) =
            timelock.getScheduledOperationDetails(operationId);

        assertEq(retTarget, target, "Target address mismatch");
        assertEq(retValue, value, "Value mismatch");
        assertEq(retEta, eta, "Eta mismatch");
        assertEq(keccak256(retData), keccak256(data), "Data mismatch");
    }

    /// @notice Emits Queued event when scheduling an operation
    function test_If_OperationIsQueued() public {
        vm.expectEmit(true, false, false, true, address(timelock));
        emit TimelockCore.Queued(bytes32(uint256(1)), target, value, data, eta);
        _queueDefault();
    }

    /// @notice Reverts if scheduling with invalid timestamp
    function test_RevertIf_ScheduleOperationHasInvalidTimestamp() public {
        uint256 invalidTimestamp = block.timestamp;
        vm.warp(block.timestamp + 2 days);
        vm.expectRevert(TimelockCore.InvalidTimestamp.selector);
        timelock.queue{value: value}(target, data, invalidTimestamp);
    }

    /// @notice Test that scheduling identical operations results in different IDs
    function test_If_ScheduleIdenticalOperationsGetDifferentIds() public {
        uint256 scheduledEta = block.timestamp + 2 days;
        bytes32 firstOpId = timelock.queue{value: value}(target, data, scheduledEta);
        bytes32 secondOpId = timelock.queue{value: value}(target, data, scheduledEta);
        assertTrue(firstOpId != secondOpId, "Operation IDs should be different");
    }

    // --- Cancellation Tests ---

    /// @notice Cancels a scheduled operation and emits Canceled event
    function test_If_CancelScheduledOperation() public {
        operationId = _queueDefault();
        vm.expectEmit(true, false, false, true, address(target));
        emit TimelockCore.Canceled(operationId);
        timelock.cancel(operationId);
    }

    /// @notice Cancelling a non-existent operation should not revert
    function test_If_CancelScheduledOperation_EvenIfNotQueued() public {
        timelock.cancel(bytes32(uint256(999)));
    }

    // --- Execution Tests ---

    /// @notice Executes a queued operation after eta and emits Executed event
    function test_If_ExecuteQueuedOperation() public {
        operationId = _queueDefault();
        vm.warp(eta);
        vm.expectEmit(true, false, false, true, address(target));
        emit TimelockCore.Executed(
            operationId,
            target,
            value,
            data,
            block.timestamp
        );
        timelock.execute(operationId);
    }

    /// @notice Executes a queued operation with transfer value
    function test_If_ExecuteQueuedOperationWithTransferValue() public {
        operationIdWithTransferValue = _queueWithTransferValue();
        address tester = makeAddr("tester");
        vm.warp(eta);
        vm.deal(tester, 10 ether);
        vm.expectEmit(true, false, false, true, address(target));
        emit TimelockCore.Executed(
            operationIdWithTransferValue,
            target,
            transferValue,
            data,
            eta
        );
        vm.prank(tester);
        timelock.executeWithValue{value: 2 * transferValue}(operationIdWithTransferValue);
    }

    /// @notice Reverts if trying to execute with lower transfer value
    function test_RevertIf_ExecuteQueuedOperationWithLowerTransferValue() public {
        uint256 executionValue = transferValue;
        address tester = makeAddr("tester");
        vm.deal(tester, executionValue);
        operationIdWithTransferValue = _queueWithTransferValue();
        vm.warp(eta);
        vm.deal(tester, 10 ether);
        vm.prank(tester);
        timelock.executeWithValue{value: executionValue}(operationIdWithTransferValue);
    }

    /// @notice Reverts if queued amount is moved before execution
    function test_RevertIf_ExecuteQueuedOperationPerformedAfterMovingQueuedAmount() public {
        operationIdWithTransferValue = _queueWithTransferValue();
        address randomUser = makeAddr("randomUser");
        vm.prank(randomUser);
        timelock.transferOut(transferValue);
        address tester = makeAddr("tester");
        uint256 executionValue = 10 * transferValue;
        executionValue; // suppress unused local variable warning
        vm.warp(eta);
        vm.deal(tester, 10 ether);
        vm.expectRevert(
            abi.encodeWithSignature(
                "InsufficientFunds(uint256,uint256)",
                transferValue,
                0
            )
        );
        vm.prank(tester);
        timelock.execute(operationIdWithTransferValue);
    }

    /// @notice Reverts if queued amount is moved and only partial value sent
    function test_RevertIf_ExecuteQueuedOperationPerformedAfterMovingQueuedAmountAndSendingTransferAmount() public {
        operationIdWithTransferValue = _queueWithTransferValue();
        address randomUser = makeAddr("randomUser");
        vm.prank(randomUser);
        timelock.transferOut(transferValue);
        address tester = makeAddr("tester");
        uint256 executionValue = transferValue;
        vm.warp(eta);
        vm.deal(tester, 10 ether);
        vm.expectRevert(
            abi.encodeWithSignature(
                "InsufficientFunds(uint256,uint256)",
                transferValue,
                executionValue / 2
            )
        );
        vm.prank(tester);
        timelock.executeWithValue{value: executionValue}(operationIdWithTransferValue);
    }

    /// @notice Succeeds if enough value is sent after queued amount is moved
    function test_If_ExecuteQueuedOperationPerformedAfterMovingQueuedAmountAndSendingTransferAmount() public {
        operationIdWithTransferValue = _queueWithTransferValue();
        address randomUser = makeAddr("randomUser");
        vm.prank(randomUser);
        timelock.transferOut(transferValue);
        address tester = makeAddr("tester");
        uint256 executionValue = 2 * transferValue;
        vm.warp(eta);
        vm.deal(tester, 10 ether);
        vm.prank(tester);
        timelock.executeWithValue{value: executionValue}(operationIdWithTransferValue);
    }

    /// @notice Reverts if trying to execute before eta
    function test_ExecuteOperation_TimelockNotReached() public {
        operationId = _queueDefault();
        vm.expectRevert(TimelockCore.TimelockNotReached.selector);
        timelock.execute(operationId);
    }

    /// @notice Reverts if trying to execute a non-existent operation
    function test_ExecuteOperation_TimelockDoesNotExist() public {
        vm.expectRevert(TimelockCore.TimelockDoesNotExist.selector);
        timelock.execute(bytes32(uint256(999)));
    }

    /// @notice Reverts if the target call fails during execution
    function test_RevertIf_ExecuteScheduledOperation() public {
        operationId = _queueDefault();
        vm.warp(eta);

        vm.prank(target);
        vm.mockCallRevert(target, data, bytes(""));

        vm.expectRevert(
            abi.encodeWithSelector(
                TimelockCore.OperationExecutionFailed.selector,
                operationId
            )
        );
        timelock.execute(operationId);
    }

    // --- ETH with Operations Tests ---

    /// @notice Tests that operations can be scheduled and executed with ETH
    function test_If_ScheduleAndExecuteOperationWithReceivedEth() public {
        // Schedule an operation that uses ETH to transfer to external address
        address recipient = makeAddr("recipient");
        uint256 operationValue = 1 ether;
        uint256 scheduledEta = block.timestamp + 2 days;
        bytes memory operationData = "";

        // Fund and schedule the operation in one call, capturing the operation ID
        bytes32 opId = timelock.queue{value: operationValue}(recipient, operationData, scheduledEta);

        uint256 recipientBalanceBefore = recipient.balance;

        // Execute the operation
        vm.warp(scheduledEta);
        timelock.execute(opId);

        // Verify the operation executed successfully
        assertEq(
            address(timelock).balance,
            0,
            "Contract balance should be zero after operation"
        );
        assertEq(
            recipient.balance,
            recipientBalanceBefore + operationValue,
            "Recipient should receive the ETH"
        );
    }
}
