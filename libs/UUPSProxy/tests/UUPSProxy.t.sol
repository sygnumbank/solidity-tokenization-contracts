// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import 'forge-std/Test.sol';
import '../contracts/UUPSProxy.sol';
import {Initializable} from 'libs/Initializable/Initializable.sol';
import 'libs/UUPS/UUPSUpgradeable.sol';
import {IERC1967} from 'libs/UUPS//interface/IERC1967.sol';

contract MockImplementation is Initializable, UUPSUpgradeable {
    uint256 public value;
    address public admin;

    // Custom error for unauthorized access
    error Unauthorized();

    // Custom modifier for access control
    modifier onlyAdmin() {
        if (msg.sender != admin) {
            revert Unauthorized();
        }
        _;
    }

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _setInitialized();
    }

    function initialize(address _admin) public initializer {
        admin = _admin;
        // UUPSUpgradeable doesn't require explicit initialization in v5.3.0
        // Just setting admin is enough for our purposes
    }

    function setValue(uint256 _value) external {
        value = _value;
    }

    function _authorizeUpgrade(
        address _newImplementation,
        bytes memory _data
    ) internal view override onlyAdmin {}
}

contract SimpleValidImplementation {
    uint256 public value;

    constructor() {
        value = 42;
    }

    function proxiableUUID() external pure returns (bytes32) {
        return bytes32(uint256(keccak256('eip1967.proxy.implementation')) - 1);
    }
}

contract InvalidImplementation {
    function proxiableUUID() external pure returns (bytes32) {
        return bytes32(uint256(keccak256('random')) - 1);
    }
}

contract ValidFallbackImplementation {
    receive() external payable {}
    fallback() external payable {}

    function proxiableUUID() external pure returns (bytes32) {
        return bytes32(uint256(keccak256('eip1967.proxy.implementation')) - 1);
    }
}

contract RevertingImplementation {
    function proxiableUUID() external pure returns (bytes32) {
        return bytes32(uint256(keccak256('eip1967.proxy.implementation')) - 1);
    }
    function willRevert() external pure {
        revert('Always reverts');
    }
}

contract UUPSProxyTest is Test {
    UUPSProxy private proxy;
    MockImplementation private mockImplementation;
    MockImplementation private proxiedImplementation;
    address public admin;

    function setUp() public {
        admin = makeAddr('admin');
        // Deploy the implementation contract
        mockImplementation = new MockImplementation();

        // Initialize the proxy with the implementation and initialization data
        bytes memory initData = abi.encodeWithSelector(
            MockImplementation.initialize.selector,
            admin
        );
        proxy = new UUPSProxy(address(mockImplementation), initData);

        // Create a reference to interact with the implementation through the proxy
        proxiedImplementation = MockImplementation(address(proxy));
    }

    function test_If_InitialImplementationAddress() public view {
        address expected = address(mockImplementation);
        address actual;
        // EIP-1967 implementation slot
        bytes32 slot = 0x360894A13BA1A3210667C828492DB98DCA3E2076CC3735A920A3CA505D382BBC;

        // Use vm.load to read storage from a specific contract
        actual = address(uint160(uint256(vm.load(address(proxy), slot))));

        assertEq(actual, expected, 'Implementation address mismatch');
    }

    function test_If_ProxyDelegatesCallsToImplementation() public {
        uint256 newValue = 42;
        proxiedImplementation.setValue(newValue);
        assertEq(
            proxiedImplementation.value(),
            newValue,
            'Proxy should delegate calls to implementation'
        );
    }

    // test case for custom error handling
    function test_If_UnauthorizedAccess() public {
        SimpleValidImplementation simpleValidImplementation = new SimpleValidImplementation();

        // Try to call setValue() on the simple valid implementation
        vm.prank(makeAddr('randomuser'));
        vm.expectRevert(MockImplementation.Unauthorized.selector);
        proxiedImplementation.upgradeToAndCall(
            address(simpleValidImplementation),
            ''
        );
    }

    function test_RevertIf_InvalidImplementation() public {
        // Create a reference to interact with the invalid implementation through the proxy
        InvalidImplementation invalidImplementation = new InvalidImplementation();
        // Try to call proxiableUUID() on the invalid implementation
        vm.expectRevert(
            abi.encodeWithSignature(
                'ERC1967InvalidImplementation(address)',
                address(invalidImplementation)
            )
        );
        new UUPSProxy(address(invalidImplementation), '');
    }

    // // test case for sending money
    function test_RevertIf_SendMoney() public {
        // Send some Ether to the proxy contract
        address sender = makeAddr('randomuser');
        deal(sender, 10 ether); // 10 Ether
        uint256 amount = 1 ether; // 1 Ether

        vm.prank(sender);
        vm.expectRevert();
        (bool success, ) = address(proxiedImplementation).call{value: amount}('');
        require(success, "Call should succeed");
    }

    function test_If_SendMoney() public {
        ValidFallbackImplementation validFallbackImplementation = new ValidFallbackImplementation();
        UUPSProxy proxyTest = new UUPSProxy(
            address(validFallbackImplementation),
            ''
        );
        // Send some Ether to the proxy contract
        address sender = makeAddr('randomuser');
        deal(sender, 10 ether); // 10 Ether
        uint256 amount = 1 ether; // 1 Ether

        vm.prank(sender);
        (bool success, ) = address(proxyTest).call{value: amount}('');
        require(success, "Call should succeed");
    }

    function test_RevertIf_Delegatecall() public {
        // Deploy the implementation that always reverts
        RevertingImplementation impl = new RevertingImplementation();
        // Deploy the proxy pointing to this implementation
        UUPSProxy proxyTest = new UUPSProxy(address(impl), '');

        RevertingImplementation proxyImpl = RevertingImplementation(
            address(proxyTest)
        );
        // Expect revert with the revert reason from the implementation
        vm.expectRevert(bytes('Always reverts'));
        // Call the function via the proxy (triggers fallback -> _delegate)
        proxyImpl.willRevert();
    }

    function test_Upgrade_HappyPath() public {
        // Deploy a new implementation
        SimpleValidImplementation simpleValidImplementation = new SimpleValidImplementation();
        uint256 initialValue = 34;
        proxiedImplementation.setValue(initialValue);

        // Upgrade to the new implementation
        vm.prank(admin);
        proxiedImplementation.upgradeToAndCall(
            address(simpleValidImplementation),
            ''
        );

        // Verify that the implementation address has changed
        address expected = address(simpleValidImplementation);
        address actual;
        bytes32 slot = 0x360894A13BA1A3210667C828492DB98DCA3E2076CC3735A920A3CA505D382BBC;
        actual = address(uint160(uint256(vm.load(address(proxy), slot))));
        assertEq(actual, expected, 'Implementation address should be updated');

        // Verify that state is preserved (in this case, the new implementation has a default value)
        SimpleValidImplementation upgradedImplementation = SimpleValidImplementation(
                address(proxy)
            );
        assertEq(
            upgradedImplementation.value(),
            initialValue,
            'State should be preserved'
        );
    }

    function test_Upgrade_EventEmission() public {
        // Deploy a new implementation
        SimpleValidImplementation newImplementation = new SimpleValidImplementation();

        // Expect the Upgraded event
        vm.expectEmit(true, false, false, true, address(proxy));
        emit IERC1967.Upgraded(address(newImplementation));

        // Upgrade to the new implementation
        vm.prank(admin);
        proxiedImplementation.upgradeToAndCall(address(newImplementation), '');
    }
}
