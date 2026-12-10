// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import 'forge-std/Test.sol';
import {Initializable} from 'libs/Initializable/Initializable.sol';
import {InitializableCore} from 'libs/Initializable/InitializableCore.sol';

contract MockInitializable is Initializable {
    error FailedInitialization();
    uint256 public value;

    function initialize(uint256 _value) public initializer {
        value = _value;
    }

    function reset() public {
        _resetInitialized();
    }
}

contract InitializableTest is Test {
    MockInitializable public initializable;

    function setUp() public {
        initializable = new MockInitializable();
    }

    function test_If_InitializationWorks() public {
        initializable.initialize(123);
        assertEq(initializable.value(), 123, 'Value should be initialized');
        assertTrue(
            initializable.isInitialized(),
            'isInitialized() should return true'
        );
    }

    function test_If_InitializedEventEmitted() public {
        vm.expectEmit();
        emit InitializableCore.Initialized();
        initializable.initialize(123);
    }

    function test_If_ResetInitialization() public {
        initializable.reset();
        assertFalse(
            initializable.isInitialized(),
            'Should not be initialized after reset'
        );
    }

    function test_If_ResetInitializationAndReInitialize() public {
        initializable.reset();
        assertFalse(
            initializable.isInitialized(),
            'Should not be initialized after reset'
        );
        initializable.initialize(456);
        assertEq(initializable.value(), 456, 'Value should be initialized');
    }

    function test_RevertIf_AlreadyInitialized() public {
        initializable.initialize(123);
        vm.expectRevert(InitializableCore.InvalidInitialization.selector);
        initializable.initialize(456);
    }

    function test_If_InitializedAndResetInitializationAndReInitialize() public {
        initializable.initialize(123);
        assertEq(initializable.value(), 123, 'Value should be initialized');
        assertTrue(
            initializable.isInitialized(),
            'isInitialized() should return true'
        );
        initializable.reset();
        assertFalse(
            initializable.isInitialized(),
            'Should not be initialized after reset'
        );
        initializable.initialize(456);
        assertEq(initializable.value(), 456, 'Value should be initialized');
    }
}
