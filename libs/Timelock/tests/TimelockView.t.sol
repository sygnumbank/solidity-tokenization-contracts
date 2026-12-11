// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {TimelockView} from "libs/Timelock/TimelockView.sol";

/**
 * @title TestTimelockView
 * @notice Mock implementation of TimelockView for testing
 * @dev Exposes internal functions for test setup
 */
contract TestTimelockView is TimelockView {
    function scheduleOperationForTesting(
        address _target,
        bytes calldata _data,
        uint256 _eta
    ) external payable returns (bytes32) {
        return _scheduleOperation(_target, _data, _eta);
    }

    function cancelOperationForTesting(bytes32 _operationId) external {
        _cancelScheduledOperation(_operationId);
    }
}

contract TimelockViewTest is Test {
    TestTimelockView internal testContract;

    // Test addresses and data
    address internal targetAddress = makeAddr("target");
    address internal caller = makeAddr("caller");
    bytes internal callData = abi.encodeWithSignature("test()");

    function setUp() public {
        testContract = new TestTimelockView();
    }

    /* ======== TEST getScheduledOperationDetails() ======== */

    function test_getScheduledOperationDetails_ReturnsZeroForNonexistentOperation() public view {
        bytes32 nonExistentId = keccak256("nonexistent");
        (address target, bytes memory data, uint256 value, uint256 eta) =
            testContract.getScheduledOperationDetails(nonExistentId);

        assertEq(target, address(0));
        assertEq(data.length, 0);
        assertEq(value, 0);
        assertEq(eta, 0);
    }

    function test_getScheduledOperationDetails_ReturnsScheduledOperation() public {
        uint256 eta = block.timestamp + 1 days;
        uint256 value = 100 wei;

        bytes32 operationId = testContract.scheduleOperationForTesting{value: value}(
            targetAddress,
            callData,
            eta
        );

        (address target, bytes memory data, uint256 returnedValue, uint256 returnedEta) =
            testContract.getScheduledOperationDetails(operationId);

        assertEq(target, targetAddress);
        assertEq(returnedValue, value);
        assertEq(returnedEta, eta);
        assertEq(data, callData);
    }

    function test_getScheduledOperationDetails_WithDifferentValues() public {
        uint256 eta1 = block.timestamp + 1 days;
        uint256 eta2 = block.timestamp + 2 days;
        bytes memory callData2 = abi.encodeWithSignature("test2()");

        bytes32 operationId1 = testContract.scheduleOperationForTesting{value: 100}(targetAddress, callData, eta1);
        bytes32 operationId2 = testContract.scheduleOperationForTesting{value: 200}(targetAddress, callData2, eta2);

        // Check first operation
        {
            (address target, bytes memory data, uint256 returnedValue, uint256 returnedEta) =
                testContract.getScheduledOperationDetails(operationId1);
            assertEq(target, targetAddress);
            assertEq(returnedValue, 100);
            assertEq(returnedEta, eta1);
            assertEq(data, callData);
        }

        // Check second operation
        {
            (address target, bytes memory data, uint256 returnedValue, uint256 returnedEta) =
                testContract.getScheduledOperationDetails(operationId2);
            assertEq(target, targetAddress);
            assertEq(returnedValue, 200);
            assertEq(returnedEta, eta2);
            assertEq(data, callData2);
        }
    }

    function test_getScheduledOperationDetails_AfterCancellation() public {
        uint256 eta = block.timestamp + 1 days;
        bytes32 operationId = testContract.scheduleOperationForTesting{value: 100}(targetAddress, callData, eta);

        testContract.cancelOperationForTesting(operationId);

        (address target, bytes memory data, uint256 value, uint256 returnedEta) =
            testContract.getScheduledOperationDetails(operationId);

        assertEq(target, address(0));
        assertEq(data.length, 0);
        assertEq(value, 0);
        assertEq(returnedEta, 0);
    }

    function test_getScheduledOperationDetails_MultipleOperations() public {
        bytes32[] memory operationIds = new bytes32[](3);
        uint256 eta = block.timestamp + 1 days;

        for (uint256 i = 0; i < 3; i++) {
            operationIds[i] = testContract.scheduleOperationForTesting{value: i * 10}(targetAddress, callData, eta + i);
        }

        for (uint256 i = 0; i < 3; i++) {
            (address target, bytes memory data, uint256 value, uint256 returnedEta) =
                testContract.getScheduledOperationDetails(operationIds[i]);

            assertEq(target, targetAddress);
            assertEq(value, i * 10);
            assertEq(returnedEta, eta + i);
            assertEq(data, callData);
        }
    }

    /* ======== INTEGRATION TESTS ======== */

    function test_OperationLifecycle() public {
        uint256 eta = block.timestamp + 1 days;
        uint256 value = 50 wei;
        bytes32 nonExistentId = keccak256("nonexistent");

        // Initially no operation
        (address target, , , ) = testContract.getScheduledOperationDetails(nonExistentId);
        assertEq(target, address(0));

        // Schedule operation
        bytes32 operationId = testContract.scheduleOperationForTesting{value: value}(targetAddress, callData, eta);
        uint256 returnedValue;
        uint256 returnedEta;
        (target, , returnedValue, returnedEta) =
            testContract.getScheduledOperationDetails(operationId);
        assertEq(target, targetAddress);
        assertEq(returnedValue, value);
        assertEq(returnedEta, eta);

        // Cancel operation
        testContract.cancelOperationForTesting(operationId);
        (target, , , ) = testContract.getScheduledOperationDetails(operationId);
        assertEq(target, address(0));
    }
}
