// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {UUPSProxy} from '../contracts/UUPSProxy.sol';
import {Initializable} from 'libs/Initializable/Initializable.sol';
import {UUPSUpgradeable} from 'libs/UUPS/UUPSUpgradeable.sol';

// Mock implementation contract V1
contract MockImplementationV1 is Initializable, UUPSUpgradeable {
    uint256 public value;
    address public lastCaller;
    bool public initialized;

    // Custom error for authorization failures
    error UnauthorizedUpgrade(address caller);

    function initialize() public initializer {
        initialized = true;
    }

    function setValue(uint256 _value) external {
        value = _value;
        lastCaller = msg.sender;
    }

    function getValue() external view returns (uint256) {
        return value;
    }

    function _authorizeUpgrade(address _newImplementation,bytes memory _data) internal view override {
        // In this mock, we'll allow any address to upgrade for testing purposes
        // In a real implementation, this would have access controls
    }
}

// Mock implementation contract V2 with additional functionality
contract MockImplementationV2 is Initializable, UUPSUpgradeable {
    uint256 public value;
    address public lastCaller;
    bool public initialized;
    string public version;

    // Custom error for authorization failures
    error UnauthorizedUpgrade(address caller);

    function initialize() public initializer {
        initialized = true;
        version = 'V2';
    }

    function setValue(uint256 _value) external {
        value = _value;
        lastCaller = msg.sender;
    }

    function getValue() external view returns (uint256) {
        return value;
    }

    function getVersion() external view returns (string memory) {
        return version;
    }

    function _authorizeUpgrade(address _newImplementation,bytes memory _data) internal view override {
        // In this mock, we'll allow any address to upgrade for testing purposes
        // In a real implementation, this would have access controls
    }
}

// Echidna test contract
contract EchidnaUUPSProxy {
    UUPSProxy public proxy;
    MockImplementationV1 public implementationV1;
    MockImplementationV2 public implementationV2;

    // Track state for testing
    bool public proxyDeployed;
    bool public upgradePerformed;
    uint256 public testValue;

    constructor() {
        // Deploy implementation contracts
        implementationV1 = new MockImplementationV1();
        implementationV2 = new MockImplementationV2();

        // Deploy proxy during construction to ensure it's available for all tests
        bytes memory initData = abi.encodeWithSelector(
            MockImplementationV1.initialize.selector
        );
        proxy = new UUPSProxy(address(implementationV1), initData);
        proxyDeployed = true;
    }

    // Deploy the proxy with implementation V1
    function deployProxy() public {
        if (!proxyDeployed) {
            bytes memory initData = abi.encodeWithSelector(
                MockImplementationV1.initialize.selector
            );
            proxy = new UUPSProxy(address(implementationV1), initData);
            proxyDeployed = true;
        }
    }

    // Initialize the test setup automatically when Echidna starts
    // Must return a boolean for Echidna to recognize it as a test function
    function echidna_initialize() public returns (bool) {
        deployProxy();
        return true; // Indicate success
    }

    // Test proxy initialization worked correctly
    function echidnaTestInitialization() public view returns (bool) {
        if (!proxyDeployed) {
            return true; // Skip test if proxy not deployed
        }

        MockImplementationV1 proxiedContract = MockImplementationV1(
            address(proxy)
        );
        return proxiedContract.initialized();
    }

    // Test that the proxy forwards calls to the implementation
    function testSetValue(uint256 _value) public {
        if (!proxyDeployed) {
            deployProxy();
        }

        MockImplementationV1 proxiedContract = MockImplementationV1(
            address(proxy)
        );
        proxiedContract.setValue(_value);
        testValue = _value;
    }

    // Verify that value was properly set via delegation
    function echidnaTestDelegation() public view returns (bool) {
        if (!proxyDeployed) {
            return true; // Skip test if proxy not deployed
        }

        MockImplementationV1 proxiedContract = MockImplementationV1(
            address(proxy)
        );
        return proxiedContract.getValue() == testValue;
    }

    // Verify that the last caller was recorded correctly
    function echidnaTestCallerTracking() public view returns (bool) {
        if (!proxyDeployed) {
            return true; // Skip test if proxy not deployed
        }

        MockImplementationV1 proxiedContract = MockImplementationV1(
            address(proxy)
        );
        return proxiedContract.lastCaller() == address(this);
    }

    // Test the upgrade mechanism
    function upgradeToV2() public {
        if (!proxyDeployed) {
            deployProxy();
        }

        if (!upgradePerformed) {
            // Get the proxied contract to perform the upgrade
            MockImplementationV1 proxiedContract = MockImplementationV1(
                address(proxy)
            );

            // First set a value to verify it persists after upgrade
            proxiedContract.setValue(42);

            // Perform the upgrade
            UUPSUpgradeable(address(proxy)).upgradeToAndCall(
                address(implementationV2),
                '0x'
            );
            upgradePerformed = true;
        }
    }

    // Test the upgrade mechanism - expose for Echidna to call
    function echidna_upgradeToV2() public returns (bool) {
        if (!proxyDeployed) {
            deployProxy();
        }

        if (!upgradePerformed) {
            // Get the proxied contract to perform the upgrade
            MockImplementationV1 proxiedContract = MockImplementationV1(
                address(proxy)
            );

            // First set a value to verify it persists after upgrade
            proxiedContract.setValue(42);

            // Perform the upgrade
            UUPSUpgradeable(address(proxy)).upgradeToAndCall(
                address(implementationV2),
                ''
            );
            upgradePerformed = true;
        }

        return true; // Indicate success
    }

    // Verify that upgrade worked and we can access V2 functionality
    function echidnaTestUpgrade() public view returns (bool) {
        if (!proxyDeployed || !upgradePerformed) {
            return true; // Skip test if prerequisites not met
        }

        MockImplementationV2 proxiedContractV2 = MockImplementationV2(
            address(proxy)
        );

        // Check if we can access V2 specific function
        string memory version = proxiedContractV2.getVersion();
        return keccak256(bytes(version)) == keccak256(bytes('V2'));
    }

    // Verify that state was preserved after upgrade
    function echidnaTestStatePreservation() public view returns (bool) {
        if (!proxyDeployed || !upgradePerformed) {
            return true; // Skip test if prerequisites not met
        }

        MockImplementationV2 proxiedContractV2 = MockImplementationV2(
            address(proxy)
        );
        return proxiedContractV2.getValue() == 42;
    }

    // Test multiple upgrades
    function echidna_multipleUpgrades() public returns (bool) {
        if (!proxyDeployed) {
            deployProxy();
        }

        // Upgrade to V2
        if (!upgradePerformed) {
            UUPSUpgradeable(address(proxy)).upgradeToAndCall(
                address(implementationV2),
                ''
            );
            upgradePerformed = true;
        }

        // Upgrade back to V1
        UUPSUpgradeable(address(proxy)).upgradeToAndCall(
            address(implementationV1),
            ''
        );

        // Upgrade to V2 again
        UUPSUpgradeable(address(proxy)).upgradeToAndCall(
            address(implementationV2),
            ''
        );

        return true; // Indicate success
    }

    // This should always return true (sanity check for Echidna)
    function echidnaAlwaysTrue() public pure returns (bool) {
        return true;
    }
}
