// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {PausableSygToken} from "../contracts/PausableSygToken.sol";
import {TestHelper, MockSygFactory} from "./TestHelper.sol";

/**
 * @title TestablePausableSygToken
 * @notice Testable implementation of PausableSygToken
 */
contract TestablePausableSygToken is PausableSygToken {
    uint16[] private groupIds;

    constructor(address _permissionManager) {
        _permissioned_init(_permissionManager);
    }

    function setGroupIds(uint16[] memory _groupIds) external {
        groupIds = _groupIds;
    }
}

contract PausableSygTokenTest is TestHelper {
    TestablePausableSygToken public token;
    MockSygFactory public mockFactory;

    address constant PAUSER = address(0x100);
    address constant NON_PAUSER = address(0x200);

    function setUp() public {
        mockFactory = new MockSygFactory();
        token = new TestablePausableSygToken(address(mockFactory));

        // Setup token info and group IDs
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(token), groupIds, 0);
        token.setGroupIds(groupIds);

        // Set PAUSER role
        vm.prank(address(token));
        mockFactory.setPauser(PAUSER, 1, true);
    }

    /* ======== PAUSE TESTS ======== */

    function test_Pause_SucceedsWhenCallerHasPauserRole() public {
        assertFalse(token.isPaused());

        vm.prank(PAUSER);
        token.pause();

        assertTrue(token.isPaused());
    }

    function test_Pause_RevertsWhenCallerNotAuthorized() public {
        vm.prank(NON_PAUSER);
        vm.expectRevert();
        token.pause();
    }

    /* ======== UNPAUSE TESTS ======== */

    function test_Unpause_SucceedsWhenCallerHasPauserRole() public {
        // First pause
        vm.prank(PAUSER);
        token.pause();
        assertTrue(token.isPaused());

        // Then unpause
        vm.prank(PAUSER);
        token.unpause();
        assertFalse(token.isPaused());
    }

    function test_Unpause_RevertsWhenCallerNotAuthorized() public {
        // First pause as authorized user
        vm.prank(PAUSER);
        token.pause();

        // Try to unpause as non-authorized user
        vm.prank(NON_PAUSER);
        vm.expectRevert();
        token.unpause();
    }
}
