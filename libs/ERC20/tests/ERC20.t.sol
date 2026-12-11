// SPDX-License-Identifier: AGPL-3.0-only
pragma solidity >=0.8.0;

import "forge-std/Test.sol";
import "../ERC20.sol";
import "../mocks/ERC20Mock.sol";

/**
 * @title TestERC20
 * @notice Minimal ERC20 implementation for direct ERC20.sol coverage
 */
contract TestERC20 is ERC20 {
    function initialize(
        string memory _name,
        string memory _symbol,
        uint8 _decimals
    ) public {
        _erc20_init(_name, _symbol, _decimals);
    }

    function mint(address _to, uint256 _amount) public {
        _mint(_to, _amount);
    }

    function getDomainSeparator() public view returns (bytes32) {
        return _DOMAIN_SEPARATOR();
    }

    function getInternalDomainSeparator() public view returns (bytes32) {
        return DOMAIN_SEPARATOR();
    }
}

contract ERC20DirectTest is Test {
    TestERC20 public token;
    address public owner;
    address public user1;
    address public user2;
    uint256 public initialSupply;

    function setUp() public {
        owner = address(this);
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        token = new TestERC20();
        token.initialize("Direct Token", "DIR", 18);
        initialSupply = 1_000_000 * 1e18;
        token.mint(owner, initialSupply);
    }

    function testApproveDirect() public {
        bool ok = token.approve(user1, 123);
        assertTrue(ok);
        assertEq(token.allowance(owner, user1), 123);
    }

    function testTransferDirect() public {
        bool ok = token.transfer(user1, 100);
        assertTrue(ok);
        assertEq(token.balanceOf(user1), 100);
    }

    function testTransferFromDirect() public {
        token.approve(user1, 50);
        vm.prank(user1);
        bool ok = token.transferFrom(owner, user2, 50);
        assertTrue(ok);
        assertEq(token.balanceOf(user2), 50);
        assertEq(token.allowance(owner, user1), 0);
    }

    function testMetadataFunctionsDirect() public view {
        assertEq(token.name(), "Direct Token");
        assertEq(token.symbol(), "DIR");
        assertEq(token.decimals(), 18);
        assertEq(token.totalSupply(), initialSupply);
        assertEq(token.nonces(owner), 0);
    }

    function testPermitDirect() public {
        uint256 privKey = 0xA11CE;
        address signer = vm.addr(privKey);
        token.mint(signer, 1000);
        uint256 value = 42;
        uint256 deadline = block.timestamp + 1 hours;
        bytes32 domainSeparator = token.getDomainSeparator();
        bytes32 permitHash = keccak256(
            abi.encodePacked(
                "\x19\x01",
                domainSeparator,
                keccak256(
                    abi.encode(
                        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                        signer,
                        user1,
                        value,
                        token.nonces(signer),
                        deadline
                    )
                )
            )
        );
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privKey, permitHash);
        token.permit(signer, user1, value, deadline, v, r, s);
        assertEq(token.allowance(signer, user1), value);
    }

    function testDomainSeparatorInternal() public view {
        bytes32 domainSep1 = token.getDomainSeparator();
        bytes32 domainSep2 = token.getInternalDomainSeparator();
        assertEq(domainSep1, domainSep2, "Internal and external domain separator should match");
    }

    function testDomainSeparatorPublic() public view {
        bytes32 domainSeparator = token.DOMAIN_SEPARATOR();
        assertEq(domainSeparator, token.getDomainSeparator(), "DOMAIN_SEPARATOR() should match internal getter");
    }
}
