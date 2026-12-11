// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {UUPSNotUpgradeable} from "../UUPSNotUpgradeable.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";

/**
 * @title MockUUPSNotUpgradeable
 * @notice Mock implementation for testing UUPSNotUpgradeable
 */
contract MockUUPSNotUpgradeable is UUPSNotUpgradeable {
    uint256 public value;

    function setValue(uint256 _newValue) external {
        value = _newValue;
    }

    function getValue() external view returns (uint256) {
        return value;
    }
}

/**
 * @title UUPSNotUpgradeableTest
 * @notice Comprehensive test suite for UUPSNotUpgradeable contract
 */
contract UUPSNotUpgradeableTest is Test {
    /* ======== CONSTANTS ======== */

    /// @dev ERC-1967 implementation slot (keccak256('eip1967.proxy.implementation') - 1)
    bytes32 private constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    /* ======== STATE VARIABLES ======== */

    MockUUPSNotUpgradeable public implementation;
    UUPSProxy public proxy;
    MockUUPSNotUpgradeable public proxiedContract;

    function setUp() public {
        // Deploy implementation
        implementation = new MockUUPSNotUpgradeable();

        // Deploy proxy pointing to implementation
        proxy = new UUPSProxy(address(implementation), "");

        // Create interface to interact through proxy
        proxiedContract = MockUUPSNotUpgradeable(address(proxy));
    }

    /* ======== PROXIABLE UUID TESTS ======== */

    function test_ProxiableUUID_ReturnsCorrectSlot() public view {
        // Call on implementation directly
        bytes32 uuid = implementation.proxiableUUID();
        assertEq(uuid, IMPLEMENTATION_SLOT);
    }

    function test_ProxiableUUID_RevertsWhenCalledThroughProxy() public {
        // Calling proxiableUUID through proxy should revert
        vm.expectRevert(UUPSNotUpgradeable.UUPSUnauthorizedCallContext.selector);
        proxiedContract.proxiableUUID();
    }

    function test_ProxiableUUID_WorksOnMultipleInstances() public {
        // Deploy another instance
        MockUUPSNotUpgradeable implementation2 = new MockUUPSNotUpgradeable();
        
        // Both should return the same slot
        bytes32 uuid1 = implementation.proxiableUUID();
        bytes32 uuid2 = implementation2.proxiableUUID();
        
        assertEq(uuid1, uuid2);
        assertEq(uuid1, IMPLEMENTATION_SLOT);
    }

    /* ======== INTEGRATION TESTS ======== */

    function test_CanBeUsedBehindProxy() public {
        // Verify contract works through proxy
        assertEq(proxiedContract.getValue(), 0);
        
        proxiedContract.setValue(42);
        assertEq(proxiedContract.getValue(), 42);
        
        proxiedContract.setValue(100);
        assertEq(proxiedContract.getValue(), 100);
    }

    function test_ImplementationIsIsolatedFromProxy() public {
        // Set value through proxy
        proxiedContract.setValue(42);
        
        // Implementation's storage should be unchanged
        assertEq(implementation.getValue(), 0);
        
        // Set value on implementation
        implementation.setValue(100);
        
        // Proxy's storage should be unchanged
        assertEq(proxiedContract.getValue(), 42);
    }

    function test_ProxiableUUID_CanBeUsedForValidation() public view {
        // Simulate what UUPSUtils._checkValidImplementation does
        bytes32 slot = implementation.proxiableUUID();
        assertEq(slot, IMPLEMENTATION_SLOT, "Implementation must return correct slot");
    }

    /* ======== INTERFACE COMPLIANCE TESTS ======== */

    function test_ImplementsIERC1822Proxiable() public view {
        // Verify the interface is properly implemented
        bytes32 uuid = implementation.proxiableUUID();
        assertTrue(uuid != bytes32(0), "Should return non-zero UUID");
    }

    /* ======== FUZZ TESTS ======== */

    function testFuzz_ProxiableUUID_AlwaysReturnsConstant(uint256) public view {
        // No matter what, proxiableUUID should always return the same value
        bytes32 uuid = implementation.proxiableUUID();
        assertEq(uuid, IMPLEMENTATION_SLOT);
    }

    function testFuzz_ValueStorage(uint256 _value) public {
        // Test that contract functions work with any value
        proxiedContract.setValue(_value);
        assertEq(proxiedContract.getValue(), _value);
    }

    function test_GetImplementation_ReadsFromCorrectSlot() public view {
        // Manually read from the implementation slot
        bytes32 slot = vm.load(address(proxy), IMPLEMENTATION_SLOT);
        address manuallyReadImpl = address(uint160(uint256(slot)));
        
        // Compare with getImplementation result
        address impl = proxiedContract.getImplementation();
        
        assertEq(impl, manuallyReadImpl, "Should read from correct ERC-1967 slot");
        assertEq(impl, address(implementation));
    }
}
