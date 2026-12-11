// SPDX-License-Identifier: AGPL-3.0-only
pragma solidity >=0.8.0;

import {ERC20View} from "libs/ERC20/ERC20View.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title ERC20
 * @author SYGNUM AG - Blockchain team 3301
 * @dev Standard ERC20 implementation that extends ERC20View
 * and exposes the basic ERC20 interface functions.
 */
contract ERC20 is ERC20View {
    /*//////////////////////////////////////////////////////////////
                        EXTERNAL/PUBLIC FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Approves the spender to spend tokens on behalf of the caller.
     * @param _spender The address allowed to spend tokens
     * @param _amount The amount of tokens the spender is allowed to spend
     * @return A boolean indicating whether the operation succeeded
     */
    function approve(address _spender, uint256 _amount) public virtual returns (bool) {
        return _approve(msg.sender, _spender, _amount);
    }

    /**
     * @dev Transfers tokens from the caller to the recipient.
     * @param _to The address to transfer tokens to
     * @param _amount The amount of tokens to transfer
     * @return A boolean indicating whether the operation succeeded
     */
    function transfer(address _to, uint256 _amount) public virtual returns (bool) {
        return _transfer(msg.sender, _to, _amount);
    }

    /**
     * @dev Transfers tokens from one address to another using the allowance mechanism.
     * @param _from The address to transfer tokens from
     * @param _to The address to transfer tokens to
     * @param _amount The amount of tokens to transfer
     * @return A boolean indicating whether the operation succeeded
     */
    function transferFrom(
        address _from,
        address _to,
        uint256 _amount
    ) public virtual returns (bool) {
        return _transferFrom(_from, _to, _amount);
    }

    /**
     * @dev EIP-2612 permit function to approve spending via signed message.
     * @param _owner The token owner's address
     * @param _spender The spender's address
     * @param _value The amount of tokens to approve
     * @param _deadline The timestamp after which the signature is no longer valid
     * @param _v The recovery byte of the signature
     * @param _r The first 32 bytes of the signature
     * @param _s The second 32 bytes of the signature
     */
    function permit(
        address _owner,
        address _spender,
        uint256 _value,
        uint256 _deadline,
        uint8 _v,
        bytes32 _r,
        bytes32 _s
    ) public virtual {
        _permit(_owner, _spender, _value, _deadline, _v, _r, _s);
    }
}
