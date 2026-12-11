// SPDX-License-Identifier: AGPL-3.0-only
pragma solidity >=0.8.0;

import {ERC20Core} from "libs/ERC20/ERC20Core.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title ERC20View
 * @author SYGNUM AG - Blockchain team 3301
 * @notice View-only ERC20 implementation that exposes only view functions
 * @dev This contract provides read-only access to ERC20 token state without
 *      state-changing functions. It's designed for contracts that need to query
 *      token information but should not modify state directly.
 */
abstract contract ERC20View is ERC20Core {
    /*//////////////////////////////////////////////////////////////
                        EXTERNAL/PUBLIC VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns the name of the token
     * @return The name of the token
     */
    function name() public view returns (string memory) {
        return _name();
    }

    /**
     * @notice Returns the symbol of the token
     * @return The symbol of the token
     */
    function symbol() public view returns (string memory) {
        return _symbol();
    }

    /**
     * @notice Returns the number of decimals used to get its user representation
     * @return The number of decimals
     */
    function decimals() public view returns (uint8) {
        return _decimals();
    }

    /**
     * @notice Returns the amount of tokens in existence
     * @return The total supply of tokens
     */
    function totalSupply() public view returns (uint256) {
        return _totalSupply();
    }

    /**
     * @notice Returns the amount of tokens owned by account
     * @param _account The address to query the balance of
     * @return The balance of the specified address
     */
    function balanceOf(address _account) public view returns (uint256) {
        return _balanceOf(_account);
    }

    /**
     * @notice Returns the remaining number of tokens that spender will be allowed to spend on behalf of owner
     * @param _owner The address of the token owner
     * @param _spender The address of the spender
     * @return The allowance amount
     */
    function allowance(address _owner, address _spender) public view returns (uint256) {
        return _allowance(_owner, _spender);
    }

    /**
     * @notice Returns the current nonce for owner (EIP-2612)
     * @param _account The address to query the nonce of
     * @return The nonce of the specified address
     */
    function nonces(address _account) public view returns (uint256) {
        return _nonces(_account);
    }

    /**
     * @notice Returns the domain separator used in the encoding of the signature for permits (EIP-2612)
     * @return The domain separator hash
     */
    function DOMAIN_SEPARATOR() public view returns (bytes32) {
        return _DOMAIN_SEPARATOR();
    }
}
