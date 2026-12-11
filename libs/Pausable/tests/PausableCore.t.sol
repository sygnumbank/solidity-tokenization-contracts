// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import {PausableCore} from "../PausableCore.sol";

contract PausableCoreTest is Test {
    TestPausableCore private pausableCore;

    event Paused();
    event Unpaused();

    function setUp() public {
        pausableCore = new TestPausableCore();
    }

    function testInitialState() public view {
        assertFalse(pausableCore.isPaused());
    }

    function testPause() public {
        vm.expectEmit();
        emit Paused();

        pausableCore.pause();

        assertTrue(pausableCore.isPaused());
    }

    function testUnpause() public {
        pausableCore.pause();

        vm.expectEmit();
        emit Unpaused();

        pausableCore.unpause();

        assertFalse(pausableCore.isPaused());
    }

    function testPauseWhenAlreadyPaused() public {
        pausableCore.pause();

        vm.expectRevert(PausableCore.ContractPaused.selector);
        pausableCore.pause();
    }

    function testUnpauseWhenAlreadyUnpaused() public {
        vm.expectRevert(PausableCore.ContractNotPaused.selector);
        pausableCore.unpause();
    }

    function testWhenNotPausedModifier() public {
        // Should not revert when not paused
        pausableCore.callWhenNotPaused();

        // Should revert when paused
        pausableCore.pause();

        vm.expectRevert(PausableCore.ContractPaused.selector);
        pausableCore.callWhenNotPaused();
    }

    function testWhenPausedModifier() public {
        // Should revert when not paused
        vm.expectRevert(PausableCore.ContractNotPaused.selector);
        pausableCore.callWhenPaused();

        // Should not revert when paused
        pausableCore.pause();
        pausableCore.callWhenPaused();
    }

    function testMultiplePauseUnpauseCycles() public {
        // Test multiple cycles
        for (uint256 i = 0; i < 3; i++) {
            assertFalse(pausableCore.isPaused());

            pausableCore.pause();
            assertTrue(pausableCore.isPaused());

            pausableCore.unpause();
            assertFalse(pausableCore.isPaused());
        }
    }
}

contract TestPausableCore is PausableCore {
    function pause() external {
        _pause();
    }

    function unpause() external {
        _unpause();
    }

    function isPaused() external view returns (bool) {
        return _isPaused();
    }

    function callWhenNotPaused() external whenNotPaused {
        // Function that can only be called when not paused
    }

    function callWhenPaused() external whenPaused {
        // Function that can only be called when paused
    }
}
