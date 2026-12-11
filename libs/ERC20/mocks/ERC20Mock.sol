// SPDX-License-Identifier: AGPL-3.0-only
pragma solidity >=0.8.0;

import "../ERC20Core.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title ERC20Mock
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Concrete implementation of abstract ERC20 for testing
 * @dev Exposes all internal functions from ERC20 for testing purposes
 */
contract ERC20Mock is ERC20Core {
    /**
     * @notice Initializes the ERC20 token with name, symbol and decimals
     * @param _name The name of the token
     * @param _symbol The symbol of the token
     * @param _decimals The number of decimals for the token
     */
    constructor(string memory _name, string memory _symbol, uint8 _decimals) {
        _erc20_init(_name, _symbol, _decimals);
    }

    /* ======== EXTERNAL/PUBLIC VIEW/PURE FUNCTIONS ======== */

    /**
     * @notice Gets the name of the token
     * @return The token name
     */
    function name() public view returns (string memory) {
        return _name();
    }

    /**
     * @notice Gets the symbol of the token
     * @return The token symbol
     */
    function symbol() public view returns (string memory) {
        return _symbol();
    }

    /**
     * @notice Gets the number of decimals for the token
     * @return The number of decimals
     */
    function decimals() public view returns (uint8) {
        return _decimals();
    }

    /**
     * @notice Gets the total supply of tokens
     * @return The total supply
     */
    function totalSupply() public view returns (uint256) {
        return _totalSupply();
    }

    /**
     * @notice Gets the balance of tokens for an account
     * @param _account The account to check
     * @return The balance of the account
     */
    function balanceOf(address _account) public view returns (uint256) {
        return _balanceOf(_account);
    }

    /**
     * @notice Gets the allowance for a spender from an owner
     * @param _owner The owner of the tokens
     * @param _spender The address authorized to spend tokens
     * @return The allowance amount
     */
    function allowance(address _owner, address _spender) public view returns (uint256) {
        return _allowance(_owner, _spender);
    }

    /**
     * @notice Gets the current nonce for an account (used for permit)
     * @param _account The account to check
     * @return The current nonce
     */
    function nonces(address _account) public view returns (uint256) {
        return _nonces(_account);
    }

    /* ======== EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS ======== */
    
    /**
     * @notice Approves spender to use a specific amount of tokens
     * @param _spender The address authorized to spend tokens
     * @param _amount The amount of tokens to authorize
     * @return success True if the operation succeeded
     */
    function approve(address _spender, uint256 _amount) public returns (bool) {
        return _approve(msg.sender, _spender, _amount);
    }
    
    /**
     * @notice Transfers tokens to a recipient
     * @param _to The recipient address
     * @param _amount The amount of tokens to transfer
     * @return success True if the operation succeeded
     */
    function transfer(address _to, uint256 _amount) public returns (bool) {
        return _transfer(msg.sender, _to, _amount);
    }
    
    /**
     * @notice Transfers tokens from one address to another
     * @param _from The source address
     * @param _to The recipient address
     * @param _amount The amount of tokens to transfer
     * @return success True if the operation succeeded
     */
    function transferFrom(
        address _from,
        address _to,
        uint256 _amount
    ) public returns (bool) {
        return _transferFrom(_from, _to, _amount);
    }
    
    /**
     * @notice Allows token approvals via signature (EIP-2612)
     * @param _owner The token owner's address
     * @param _spender The address authorized to spend tokens
     * @param _value The amount of tokens to authorize
     * @param _deadline The timestamp after which the signature is no longer valid
     * @param _v The recovery id of the signature
     * @param _r The R component of the signature
     * @param _s The S component of the signature
     */
    function permit(
        address _owner,
        address _spender,
        uint256 _value,
        uint256 _deadline,
        uint8 _v,
        bytes32 _r,
        bytes32 _s
    ) public {
        _permit(_owner, _spender, _value, _deadline, _v, _r, _s);
    }
    
    /**
     * @notice Gets the domain separator for EIP-2612 signatures
     * @return The domain separator
     */
    function DOMAIN_SEPARATOR() public view returns (bytes32) {
        return _DOMAIN_SEPARATOR();
    }
    
    /**
     * @notice Creates new tokens and assigns them to the recipient
     * @param _to The address that will receive the minted tokens
     * @param _amount The amount of tokens to mint
     */
    function mint(address _to, uint256 _amount) public {
        _mint(_to, _amount);
    }
    
    /**
     * @notice Destroys tokens from the specified account
     * @param _from The address that will have tokens burned
     * @param _amount The amount of tokens to burn
     */
    function burn(address _from, uint256 _amount) public {
        _burn(_from, _amount);
    }
}
