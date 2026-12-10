// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import {PermissionedView} from "libs/Permissioned/PermissionedView.sol";

/**
 * @title TestPermissionedView
 * @notice Mock implementation of PermissionedView for testing
 * @dev Exposes internal functions for test setup
 */
contract TestPermissionedView is PermissionedView {
    function setPermissionManagerAddressForTesting(address _permissionManager) external {
        _setPermissionManagerAddress(_permissionManager);
    }
}

contract PermissionedViewTest is Test {
    TestPermissionedView internal testContract;
    address internal permissionManager = makeAddr("permissionManager");
    address internal user1 = makeAddr("user1");
    address internal user2 = makeAddr("user2");

    function setUp() public {
        testContract = new TestPermissionedView();
    }

    /* ======== TEST getPermissionManagerAddress() ======== */

    function test_getPermissionManagerAddress_ReturnsZeroAddressInitially() public view {
        assertEq(testContract.getPermissionManagerAddress(), address(0));
    }

    function test_getPermissionManagerAddress_ReturnsSetAddress() public {
        testContract.setPermissionManagerAddressForTesting(permissionManager);
        assertEq(testContract.getPermissionManagerAddress(), permissionManager);
    }

    function test_getPermissionManagerAddress_ReturnsUpdatedAddress() public {
        testContract.setPermissionManagerAddressForTesting(permissionManager);
        assertEq(testContract.getPermissionManagerAddress(), permissionManager);

        testContract.setPermissionManagerAddressForTesting(user1);
        assertEq(testContract.getPermissionManagerAddress(), user1);
    }

    function test_getPermissionManagerAddress_CanBeSetToZero() public {
        testContract.setPermissionManagerAddressForTesting(permissionManager);
        assertNotEq(testContract.getPermissionManagerAddress(), address(0));

        testContract.setPermissionManagerAddressForTesting(address(0));
        assertEq(testContract.getPermissionManagerAddress(), address(0));
    }

    function test_getPermissionManagerAddress_WithEOAAddress() public {
        testContract.setPermissionManagerAddressForTesting(user1);
        assertEq(testContract.getPermissionManagerAddress(), user1);
    }

    function test_getPermissionManagerAddress_WithContractAddress() public {
        address contractAddress = address(new TestPermissionedView());
        testContract.setPermissionManagerAddressForTesting(contractAddress);
        assertEq(testContract.getPermissionManagerAddress(), contractAddress);
    }

    function test_getPermissionManagerAddress_ConsistentAcrossMultipleCalls() public {
        testContract.setPermissionManagerAddressForTesting(permissionManager);
        address addr1 = testContract.getPermissionManagerAddress();
        address addr2 = testContract.getPermissionManagerAddress();
        assertEq(addr1, addr2);
        assertEq(addr1, permissionManager);
    }

    /* ======== INTEGRATION TESTS ======== */

    function test_MultipleContractsIndependent() public {
        TestPermissionedView contract1 = new TestPermissionedView();
        TestPermissionedView contract2 = new TestPermissionedView();

        contract1.setPermissionManagerAddressForTesting(user1);
        contract2.setPermissionManagerAddressForTesting(user2);

        assertEq(contract1.getPermissionManagerAddress(), user1);
        assertEq(contract2.getPermissionManagerAddress(), user2);
    }

    function test_AddressVariations() public {
        address[] memory addresses = new address[](5);
        addresses[0] = address(0);
        addresses[1] = user1;
        addresses[2] = user2;
        addresses[3] = permissionManager;
        addresses[4] = address(0x1);

        for (uint256 i = 0; i < addresses.length; i++) {
            testContract.setPermissionManagerAddressForTesting(addresses[i]);
            assertEq(testContract.getPermissionManagerAddress(), addresses[i]);
        }
    }
}
