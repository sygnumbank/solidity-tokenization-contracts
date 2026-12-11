// SPDX-License-Identifier: AGPL-3.0-only
pragma solidity >=0.8.0;

import "forge-std/Test.sol";
import {ERC20View} from "libs/ERC20/ERC20View.sol";

/**
 * @title TestERC20View
 * @notice Mock implementation of ERC20View for testing
 * @dev Exposes internal state-changing functions for test setup
 */
contract TestERC20View is ERC20View {
    /**
     * @notice Initializes the ERC20 token with name, symbol and decimals
     * @param _name The name of the token
     * @param _symbol The symbol of the token
     * @param _decimals The number of decimals for the token
     */
    function initialize(
        string memory _name,
        string memory _symbol,
        uint8 _decimals
    ) external {
        _erc20_init(_name, _symbol, _decimals);
    }

    /**
     * @notice Mints tokens to an address
     * @param _to The recipient address
     * @param _amount The amount to mint
     */
    function mint(address _to, uint256 _amount) external {
        _mint(_to, _amount);
    }

    /**
     * @notice Burns tokens from an address
     * @param _from The address to burn from
     * @param _amount The amount to burn
     */
    function burn(address _from, uint256 _amount) external {
        _burn(_from, _amount);
    }

    /**
     * @notice Sets allowance for testing
     * @param _owner The owner address
     * @param _spender The spender address
     * @param _amount The allowance amount
     */
    function setAllowance(
        address _owner,
        address _spender,
        uint256 _amount
    ) external {
        _approve(_owner, _spender, _amount);
    }
}

contract ERC20ViewTest is Test {
    TestERC20View internal testToken;

    // Test addresses
    address internal owner = address(this);
    address internal user1 = makeAddr("user1");
    address internal user2 = makeAddr("user2");

    // Test constants
    string internal constant TOKEN_NAME = "Test Token";
    string internal constant TOKEN_SYMBOL = "TEST";
    uint8 internal constant TOKEN_DECIMALS = 18;
    uint256 internal initialSupply;

    function setUp() public {
        testToken = new TestERC20View();
        testToken.initialize(TOKEN_NAME, TOKEN_SYMBOL, TOKEN_DECIMALS);
        initialSupply = 1_000_000 * 10**TOKEN_DECIMALS;
        testToken.mint(owner, initialSupply);
    }

    /* ======== TEST name() ======== */

    function test_name_ReturnsCorrectName() public view {
        assertEq(testToken.name(), TOKEN_NAME);
    }

    /* ======== TEST symbol() ======== */

    function test_symbol_ReturnsCorrectSymbol() public view {
        assertEq(testToken.symbol(), TOKEN_SYMBOL);
    }

    /* ======== TEST decimals() ======== */

    function test_decimals_ReturnsCorrectDecimals() public view {
        assertEq(testToken.decimals(), TOKEN_DECIMALS);
    }

    /* ======== TEST totalSupply() ======== */

    function test_totalSupply_ReturnsInitialSupply() public view {
        assertEq(testToken.totalSupply(), initialSupply);
    }

    function test_totalSupply_ReturnsUpdatedSupplyAfterMint() public {
        uint256 mintAmount = 100 * 10**TOKEN_DECIMALS;
        testToken.mint(user1, mintAmount);

        assertEq(testToken.totalSupply(), initialSupply + mintAmount);
    }

    function test_totalSupply_ReturnsUpdatedSupplyAfterBurn() public {
        uint256 burnAmount = 100 * 10**TOKEN_DECIMALS;
        testToken.burn(owner, burnAmount);

        assertEq(testToken.totalSupply(), initialSupply - burnAmount);
    }

    function test_totalSupply_ZeroWhenAllBurned() public {
        testToken.burn(owner, initialSupply);
        assertEq(testToken.totalSupply(), 0);
    }

    /* ======== TEST balanceOf() ======== */

    function test_balanceOf_ReturnsZeroForUninitializedAddress() public view {
        assertEq(testToken.balanceOf(user1), 0);
    }

    function test_balanceOf_ReturnsOwnerBalance() public view {
        assertEq(testToken.balanceOf(owner), initialSupply);
    }

    function test_balanceOf_ReturnsUpdatedBalanceAfterMint() public {
        uint256 mintAmount = 100 * 10**TOKEN_DECIMALS;
        testToken.mint(user1, mintAmount);

        assertEq(testToken.balanceOf(user1), mintAmount);
    }

    function test_balanceOf_ReturnsUpdatedBalanceAfterBurn() public {
        uint256 burnAmount = 100 * 10**TOKEN_DECIMALS;
        testToken.burn(owner, burnAmount);

        assertEq(testToken.balanceOf(owner), initialSupply - burnAmount);
    }

    function test_balanceOf_EdgeCase_FullBalance() public view {
        assertEq(testToken.balanceOf(owner), initialSupply);
    }

    /* ======== TEST allowance() ======== */

    function test_allowance_ReturnsZeroByDefault() public view {
        assertEq(testToken.allowance(owner, user1), 0);
    }

    function test_allowance_ReturnsSetAllowance() public {
        uint256 allowanceAmount = 500 * 10**TOKEN_DECIMALS;
        testToken.setAllowance(owner, user1, allowanceAmount);

        assertEq(testToken.allowance(owner, user1), allowanceAmount);
    }

    function test_allowance_ReturnsMaxUint256() public {
        uint256 maxAllowance = type(uint256).max;
        testToken.setAllowance(owner, user1, maxAllowance);

        assertEq(testToken.allowance(owner, user1), maxAllowance);
    }

    function test_allowance_DifferentOwnersAndSpenders() public {
        uint256 allowanceAmount1 = 100 * 10**TOKEN_DECIMALS;
        uint256 allowanceAmount2 = 200 * 10**TOKEN_DECIMALS;

        testToken.setAllowance(owner, user1, allowanceAmount1);
        testToken.setAllowance(user1, user2, allowanceAmount2);

        assertEq(testToken.allowance(owner, user1), allowanceAmount1);
        assertEq(testToken.allowance(user1, user2), allowanceAmount2);
        assertEq(testToken.allowance(owner, user2), 0);
    }

    /* ======== TEST nonces() ======== */

    function test_nonces_ReturnsZeroInitially() public view {
        assertEq(testToken.nonces(user1), 0);
    }

    function test_nonces_ReturnsZeroForOwner() public view {
        assertEq(testToken.nonces(owner), 0);
    }

    /* ======== TEST DOMAIN_SEPARATOR() ======== */

    function test_DOMAIN_SEPARATOR_ReturnsConsistentValue() public view {
        bytes32 sep1 = testToken.DOMAIN_SEPARATOR();
        bytes32 sep2 = testToken.DOMAIN_SEPARATOR();

        assertEq(sep1, sep2);
    }

    function test_DOMAIN_SEPARATOR_NotZero() public view {
        bytes32 sep = testToken.DOMAIN_SEPARATOR();
        assertNotEq(sep, bytes32(0));
    }

    /* ======== INTEGRATION TESTS ======== */

    function test_ViewFunctionsAfterMultipleOperations() public {
        // Mint additional tokens
        uint256 mintAmount = 500 * 10**TOKEN_DECIMALS;
        testToken.mint(user1, mintAmount);

        // Set allowance
        testToken.setAllowance(owner, user1, 1000 * 10**TOKEN_DECIMALS);

        // Verify all view functions work after state changes
        assertEq(testToken.name(), TOKEN_NAME);
        assertEq(testToken.symbol(), TOKEN_SYMBOL);
        assertEq(testToken.decimals(), TOKEN_DECIMALS);
        assertEq(testToken.totalSupply(), initialSupply + mintAmount);
        assertEq(testToken.balanceOf(owner), initialSupply);
        assertEq(testToken.balanceOf(user1), mintAmount);
        assertEq(testToken.allowance(owner, user1), 1000 * 10**TOKEN_DECIMALS);
    }

    function test_ViewFunctionsWithZeroAddresses() public {
        // Test with address(0)
        assertEq(testToken.balanceOf(address(0)), 0);
        assertEq(testToken.allowance(address(0), user1), 0);
        assertEq(testToken.nonces(address(0)), 0);
    }
}
