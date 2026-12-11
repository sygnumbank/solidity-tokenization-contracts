// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {UUPSUpgradeableView} from "libs/UUPS/UUPSUpgradeableView.sol";
import {UUPSUtils} from "libs/UUPS/UUPSUtils.sol";

/**
 * @title TestUUPSUpgradeableView
 * @notice Mock implementation of UUPSUpgradeableView for testing
 * @dev Provides a concrete implementation for testing
 */
contract TestUUPSUpgradeableView is UUPSUpgradeableView {
    function initialize() external {
        _setImplementation(address(this));
    }

    function _setImplementation(address _impl) internal {
        bytes32 slot = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;
        assembly {
            sstore(slot, _impl)
        }
    }

    function _authorizeUpgrade(address, bytes memory) internal view override {}

    function upgradeToAndCall(address _newImplementation, bytes memory _data) external {
        _upgradeToAndCall(_newImplementation, _data);
    }
}

/**
 * @title NewImplementation
 * @notice Dummy implementation contract for upgrade testing
 */
contract NewImplementation {
    function version() external pure returns (uint256) {
        return 2;
    }
}

contract UUPSUpgradeableViewTest is Test {
    TestUUPSUpgradeableView internal testContract;
    NewImplementation internal newImpl;

    function setUp() public {
        testContract = new TestUUPSUpgradeableView();
        testContract.initialize();
        newImpl = new NewImplementation();
    }

    /* ======== TEST proxiableUUID() ======== */

    function test_proxiableUUID_ReturnsERC1967Slot() public {
        bytes32 uuid = testContract.proxiableUUID();
        bytes32 expected = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;
        assertEq(uuid, expected);
    }

    function test_proxiableUUID_ConsistentAcrossMultipleCalls() public {
        bytes32 uuid1 = testContract.proxiableUUID();
        bytes32 uuid2 = testContract.proxiableUUID();
        assertEq(uuid1, uuid2);
    }

    function test_proxiableUUID_RevertsWhenCalledViaDelegatecall() public {
        bytes memory callData = abi.encodeWithSignature("proxiableUUID()");
        (bool success, ) = address(testContract).delegatecall(callData);
        assertFalse(success);
    }

    /* ======== TEST getImplementation() ======== */

    function test_getImplementation_ReturnsImplementationAddress() public {
        address impl = testContract.getImplementation();
        assertEq(impl, address(testContract));
    }

    function test_getImplementation_ReturnsCorrectAddressForProxy() public {
        address impl = testContract.getImplementation();
        assertNotEq(impl, address(0));
        assertEq(impl, address(testContract));
    }

    function test_getImplementation_ConsistentAcrossMultipleCalls() public {
        address impl1 = testContract.getImplementation();
        address impl2 = testContract.getImplementation();
        assertEq(impl1, impl2);
    }

    /* ======== INTEGRATION TESTS ======== */

    function test_MultipleContractsIndependent() public {
        TestUUPSUpgradeableView contract1 = new TestUUPSUpgradeableView();
        TestUUPSUpgradeableView contract2 = new TestUUPSUpgradeableView();

        contract1.initialize();
        contract2.initialize();

        assertEq(contract1.getImplementation(), address(contract1));
        assertEq(contract2.getImplementation(), address(contract2));
        assertEq(contract1.proxiableUUID(), contract2.proxiableUUID());
    }

    function test_ProxiableUUIDAndImplementationBothAccessible() public {
        bytes32 uuid = testContract.proxiableUUID();
        address impl = testContract.getImplementation();

        assertNotEq(uuid, bytes32(0));
        assertNotEq(impl, address(0));
    }
}
