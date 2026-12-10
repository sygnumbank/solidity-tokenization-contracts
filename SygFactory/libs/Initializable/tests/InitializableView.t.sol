// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {InitializableView} from "libs/Initializable/InitializableView.sol";

/**
 * @title TestInitializableView
 * @notice Mock implementation of InitializableView for testing
 * @dev Exposes the initializer modifier for test setup
 */
contract TestInitializableView is InitializableView {
    event TestInitialized();

    function testInitialize() external initializer {
        emit TestInitialized();
    }

    function resetForTesting() external {
        _resetInitialized();
    }
}

contract InitializableViewTest is Test {
    TestInitializableView internal testContract;

    function setUp() public {
        testContract = new TestInitializableView();
    }

    /* ======== TEST isInitialized() ======== */

    function test_isInitialized_ReturnsFalseBeforeInitialization() public view {
        assertFalse(testContract.isInitialized());
    }

    function test_isInitialized_ReturnsTrueAfterInitialization() public {
        testContract.testInitialize();
        assertTrue(testContract.isInitialized());
    }

    function test_isInitialized_PersistsAfterInitialization() public {
        testContract.testInitialize();
        assertTrue(testContract.isInitialized());
        // Call again to verify it persists
        assertTrue(testContract.isInitialized());
    }

    function test_isInitialized_RevertsOnDoubleInitialization() public {
        testContract.testInitialize();
        vm.expectRevert(abi.encodeWithSignature("InvalidInitialization()"));
        testContract.testInitialize();
    }

    function test_isInitialized_CanResetAndReinitialize() public {
        testContract.testInitialize();
        assertTrue(testContract.isInitialized());

        testContract.resetForTesting();
        assertFalse(testContract.isInitialized());

        testContract.testInitialize();
        assertTrue(testContract.isInitialized());
    }

    /* ======== INTEGRATION TESTS ======== */

    function test_MultipleContractsIndependent() public {
        TestInitializableView contract1 = new TestInitializableView();
        TestInitializableView contract2 = new TestInitializableView();

        assertFalse(contract1.isInitialized());
        assertFalse(contract2.isInitialized());

        contract1.testInitialize();
        assertTrue(contract1.isInitialized());
        assertFalse(contract2.isInitialized());

        contract2.testInitialize();
        assertTrue(contract2.isInitialized());
    }
}
