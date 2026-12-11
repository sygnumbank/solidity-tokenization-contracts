// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import 'forge-std/Test.sol';
import {UUPSUpgradeable} from '../UUPSUpgradeable.sol';
import {UUPSUpgradeableCore} from '../UUPSUpgradeableCore.sol';
import {UUPSUtils} from '../UUPSUtils.sol';
import {UUPSProxy} from 'apps/UUPSProxy/contracts/UUPSProxy.sol';
import {IERC1822Proxiable} from '../interface/IERC1822.sol';
import {UUPSUpgradeableChecker} from '../utils/UUPSUpgradeableChecker.sol';

/// @title UUPSUpgradeableMock
/// @notice Minimal mock for testing UUPSUpgradeable
contract UUPSUpgradeableMock is UUPSUpgradeable {
    address public authorizedUpgrader;
    uint256 public value;

    function initialize(address _authorizedUpgrader) public {
        authorizedUpgrader = _authorizedUpgrader;
    }

    function _authorizeUpgrade(
        address,
        bytes memory
    ) internal view override {
        require(msg.sender == authorizedUpgrader, 'Not authorized');
    }

    function setValue(uint256 newValue) external payable {
        value = newValue;
    }

    function getValue() external view returns (uint256) {
        return value;
    }

    // Helper function to test _checkNonPayable path - this is payable to allow sending value
    // Not prefixed with "test" to avoid fuzzer running it
    function helperUpgradeWithEmptyDataAndValue(address _newImplementation) external payable {
        _upgradeToAndCallUUPS(_newImplementation, '');
    }
}

/// @title UUPSUpgradeableTest
/// @notice Foundry test suite for UUPSUpgradeable
contract UUPSUpgradeableTest is Test {
    // --- State variables (sorted alphabetically) ---
    address public authorizedUpgrader;
    UUPSUpgradeableMock public implementation;
    UUPSProxy public proxy;
    UUPSUpgradeableMock public proxyAsUUPS;
    address public user;

    // --- Setup ---

    /// @notice Deploys contracts and initializes proxy for each test
    function setUp() public {
        authorizedUpgrader = makeAddr('authorizedUpgrader');
        user = makeAddr('user');

        implementation = new UUPSUpgradeableMock();
        proxy = new UUPSProxy(
            address(implementation),
            abi.encodeWithSignature('initialize(address)', authorizedUpgrader)
        );
        proxyAsUUPS = UUPSUpgradeableMock(address(proxy));

        // Initialize the proxy
        proxyAsUUPS.setValue(100);
        assertEq(proxyAsUUPS.getValue(), 100, 'Proxy initialization failed');
    }

    // --- Upgrade Tests ---

    /// @notice Upgrades to a new implementation and checks state persistence
    function test_If_Upgrade() public {
        UUPSUpgradeableMock newImplementation = new UUPSUpgradeableMock();
        vm.prank(authorizedUpgrader);
        proxyAsUUPS.upgradeToAndCall(address(newImplementation), '');

        UUPSUpgradeableMock upgradedProxy = UUPSUpgradeableMock(address(proxy));
        assertEq(
            upgradedProxy.getValue(),
            100,
            'Value should persist after upgrade'
        );

        // Call a function on the new implementation
        upgradedProxy.setValue(200);
        assertEq(upgradedProxy.getValue(), 200, 'Value should be updated');
    }

    // --- Payable/NonPayable Tests ---

    /// @notice Reverts if upgradeToAndCall is called with value using low-level call
    function test_RevertIf_NonPayableUpgrade() public {
        UUPSUpgradeableMock newImplementation = new UUPSUpgradeableMock();
        vm.prank(authorizedUpgrader);
        vm.deal(authorizedUpgrader, 1 ether);
        vm.expectRevert(UUPSUtils.ERC1967NonPayable.selector);
        (bool success, ) = address(proxyAsUUPS).call{value: 1 ether}(
            abi.encodeWithSignature(
                'upgradeToAndCall(address,bytes)',
                address(newImplementation),
                ''
            )
        );
        success; // suppress unused local variable warning
    }

    // --- Access Control Tests ---

    /// @notice Reverts if unauthorized user attempts upgrade
    function test_RevertIf_UnauthorizedUpgrade() public {
        UUPSUpgradeableMock newImplementation = new UUPSUpgradeableMock();
        vm.prank(user);
        vm.expectRevert('Not authorized');
        proxyAsUUPS.upgradeToAndCall(address(newImplementation), '');
    }

    // --- Proxiable UUID Tests ---

    /// @notice Returns correct proxiableUUID from implementation
    function testProxiableUUID() public view {
        assertEq(
            implementation.proxiableUUID(),
            UUPSUtils.IMPLEMENTATION_SLOT,
            'Incorrect proxiableUUID'
        );
    }

    /// @notice Reverts if proxiableUUID is called via proxy
    function testProxiableUUIDRevertsWhenCalledViaProxy() public {
        vm.expectRevert(UUPSUpgradeableCore.UUPSUnauthorizedCallContext.selector);
        proxyAsUUPS.proxiableUUID();
    }

    // --- Direct Call Protection ---

    /// @notice Reverts if upgradeToAndCall is called directly on implementation
    function testUpgradeToAndCallRevertsWhenCalledDirectly() public {
        UUPSUpgradeableMock newImplementation = new UUPSUpgradeableMock();
        vm.prank(authorizedUpgrader);
        vm.expectRevert(UUPSUpgradeableCore.UUPSUnauthorizedCallContext.selector);
        implementation.upgradeToAndCall(address(newImplementation), '');
    }

    // --- Invalid Implementation Tests ---

    /// @notice Reverts if upgrading to zero address
    function test_RevertIf_UpgradeToZeroAddress() public {
        vm.prank(authorizedUpgrader);
        vm.expectRevert(
            abi.encodeWithSelector(
                UUPSUtils.ERC1967InvalidImplementation.selector,
                address(0)
            )
        );
        proxyAsUUPS.upgradeToAndCall(address(0), '');
    }

    /// @notice Reverts if upgrading to EOA (no code)
    function test_RevertIf_UpgradeToEOA() public {
        address eoa = makeAddr('eoa');
        vm.prank(authorizedUpgrader);
        vm.expectRevert(
            abi.encodeWithSelector(
                UUPSUtils.ERC1967InvalidImplementation.selector,
                eoa
            )
        );
        proxyAsUUPS.upgradeToAndCall(eoa, '');
    }

    /// @notice Reverts if upgrading to contract without proxiableUUID
    function test_RevertIf_UpgradeToInvalidContract() public {
        // Deploy a contract that doesn't implement IERC1822Proxiable
        MockInvalidContract invalidContract = new MockInvalidContract();
        
        // Call someFunction to achieve coverage
        uint256 result = invalidContract.someFunction();
        assertEq(result, 42, "MockInvalidContract.someFunction should return 42");
        
        vm.prank(authorizedUpgrader);
        vm.expectRevert(
            abi.encodeWithSelector(
                UUPSUtils.ERC1967InvalidImplementation.selector,
                address(invalidContract)
            )
        );
        proxyAsUUPS.upgradeToAndCall(address(invalidContract), '');
    }

    /// @notice Reverts if upgrading to contract with wrong proxiableUUID
    function test_RevertIf_UpgradeToWrongUUID() public {
        address wrongUUIDContract = address(new MockWrongUUIDContract());
        vm.prank(authorizedUpgrader);
        vm.expectRevert(
            abi.encodeWithSelector(
                UUPSUtils.ERC1967InvalidImplementation.selector,
                wrongUUIDContract
            )
        );
        proxyAsUUPS.upgradeToAndCall(wrongUUIDContract, '');
    }

    /// @notice Reverts when attempting upgrade with value and empty data (tests _checkNonPayable)
    function test_RevertIf_UpgradeWithValueAndEmptyData() public {
        UUPSUpgradeableMock newImplementation = new UUPSUpgradeableMock();
        vm.deal(address(this), 1 ether);
        vm.expectRevert(UUPSUtils.ERC1967NonPayable.selector);
        proxyAsUUPS.helperUpgradeWithEmptyDataAndValue{value: 1 ether}(address(newImplementation));
    }

    /// @notice Reverts if upgrade call delegatecall fails and returns revert data
    function test_RevertIf_UpgradeCallDelegateCallFailsWithRevertData() public {
        // Deploy a contract that always reverts with a custom error
        address revertContract = address(new MockRevertContract());
        vm.prank(authorizedUpgrader);
        vm.expectRevert(MockRevertContract.MockRevert.selector);
        proxyAsUUPS.upgradeToAndCall(
            revertContract,
            abi.encodeWithSignature("someFunction()")
        );
    }

    /// @notice Reverts if upgrade call delegatecall fails and returns empty revert data
    function test_RevertIf_UpgradeCallDelegateCallFailsWithNoRevertData() public {
        // Deploy a contract that will cause delegatecall to fail with no revert data
        address failingContract = address(new MockRevertNoDataContract());

        vm.prank(authorizedUpgrader);
        vm.expectRevert(UUPSUtils.FailedCall.selector);
        proxyAsUUPS.upgradeToAndCall(
            failingContract,
            abi.encodeWithSignature("someFunction()")
        );
    }

    // --- UUPSUpgradeableChecker Tests ---

    /// @notice Returns false for zero address
    function test_IsUUPSUpgradeable_ReturnsFalseForZeroAddress() public view {
        assertFalse(UUPSUpgradeableChecker.isUUPSUpgradeable(address(0)));
    }

    /// @notice Returns false for EOA (no code)
    function test_IsUUPSUpgradeable_ReturnsFalseForEOA() public {
        address eoa = makeAddr("eoa");
        assertFalse(UUPSUpgradeableChecker.isUUPSUpgradeable(eoa));
    }

    /// @notice Returns false for contract without proxiableUUID
    function test_IsUUPSUpgradeable_ReturnsFalseForNonUUPS() public {
        MockInvalidContract nonUUPS = new MockInvalidContract();
        assertFalse(UUPSUpgradeableChecker.isUUPSUpgradeable(address(nonUUPS)));
    }

    /// @notice Returns false for contract with invalid proxiableUUID response
    function test_IsUUPSUpgradeable_ReturnsFalseForInvalidResponse() public {
        MockInvalidProxiableUUIDResponse mock = new MockInvalidProxiableUUIDResponse();
        assertFalse(UUPSUpgradeableChecker.isUUPSUpgradeable(address(mock)));
    }

    /// @notice Returns true for valid UUPS upgradeable contract
    function test_IsUUPSUpgradeable_ReturnsTrueForValidUUPS() public view {
        assertTrue(UUPSUpgradeableChecker.isUUPSUpgradeable(address(implementation)));
    }

    // --- GetImplementation Tests ---

    /// @notice Returns correct implementation address from proxy
    function test_GetImplementation_ReturnsCorrectAddress() public view {
        address currentImpl = proxyAsUUPS.getImplementation();
        assertEq(
            currentImpl,
            address(implementation),
            "getImplementation should return current implementation address"
        );
    }
}

/// @notice Mock contract that doesn't implement IERC1822Proxiable
contract MockInvalidContract {
    function someFunction() external pure returns (uint256) {
        return 42;
    }
}

/// @notice Mock contract that implements IERC1822Proxiable but returns wrong UUID
contract MockWrongUUIDContract is IERC1822Proxiable {
    function proxiableUUID() external pure returns (bytes32) {
        return bytes32(uint256(0x123)); // Wrong UUID
    }
}

/// @notice Mock contract that always reverts with custom error
contract MockRevertContract is IERC1822Proxiable {
    error MockRevert();

    function proxiableUUID() external pure returns (bytes32) {
        // Return correct UUID to pass implementation check
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }

    function someFunction() external pure {
        revert MockRevert();
    }
}

/// @notice Mock contract that always reverts with no revert data
contract MockRevertNoDataContract is IERC1822Proxiable {
    function proxiableUUID() external pure returns (bytes32) {
        // Return correct UUID to pass implementation check
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }

    // This function consumes all gas, causing delegatecall to fail with no revert data
    function someFunction() external pure {
        // Infinite loop to consume all gas and revert with no data
        while (true) {}
    }
}

/// @notice Mock contract with invalid proxiableUUID response (returns less than 32 bytes)
contract MockInvalidProxiableUUIDResponse {
    // Returns data less than 32 bytes by using raw assembly
    function proxiableUUID() external pure {
        assembly {
            // Return 16 bytes (less than 32)
            let ptr := mload(0x40)
            mstore(ptr, 0x1234567890abcdef)
            return(ptr, 16)
        }
    }
}
