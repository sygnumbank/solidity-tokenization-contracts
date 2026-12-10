// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {ERC20} from "libs/ERC20/ERC20.sol";
import {RolesManager} from "./RolesManager.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title ERC20SygToken
 * @author SYGNUM AG - Blockchain team 3301
 * @notice ERC20 implementation with role-based access control and whitelist restrictions
 * @dev This contract extends ERC20 to add TOKEN_USER checks for transfers and approvals,
 *      and provides mint/burn functions restricted to authorized roles.
 *      All transfer operations respect the paused state.
 */
abstract contract ERC20SygToken is ERC20, RolesManager {
    /* ======== ERRORS ======== */

    error NotTokenUser(address account);

    /* ======== MODIFIERS ======== */

    /**
     * @notice Modifier to check if an address is a whitelisted token user
     * @param _account The address to check
     */
    modifier onlyTokenUser(address _account) {
        if (!this.isTokenUser(_account)) {
            revert NotTokenUser(_account);
        }
        _;
    }

    /* ======== EXTERNAL/PUBLIC VIEW/PURE FUNCTIONS ======== */

    /**
     * @notice Transfers tokens from caller to recipient
     * @dev Overrides ERC20 transfer to add TOKEN_USER whitelist checks and pause protection
     * @param _to The recipient address
     * @param _amount The amount to transfer
     * @return True if transfer succeeded
     */
    function transfer(
        address _to,
        uint256 _amount
    ) public virtual override requiresAuth onlyTokenUser(_to) whenNotPaused returns (bool) {
        return _transfer(msg.sender, _to, _amount);
    }

    /**
     * @notice Transfers tokens from one address to another using allowance
     * @dev Overrides ERC20 transferFrom to add TOKEN_USER whitelist checks and pause protection
     * @param _from The sender address
     * @param _to The recipient address
     * @param _amount The amount to transfer
     * @return True if transfer succeeded
     */
    function transferFrom(
        address _from,
        address _to,
        uint256 _amount
    ) public override requiresAuth onlyTokenUser(_from) onlyTokenUser(_to) whenNotPaused returns (bool) {
        return _transferFrom(_from, _to, _amount);
    }

    /**
     * @notice Approves a spender to transfer tokens on behalf of caller
     * @dev Overrides ERC20 approve to add pause protection
     * @param _spender The address allowed to spend tokens
     * @param _amount The amount of tokens the spender is allowed to spend
     * @return True if approval succeeded
     */
    function approve(
        address _spender,
        uint256 _amount
    ) public virtual override requiresAuth whenNotPaused returns (bool) {
        return _approve(msg.sender, _spender, _amount);
    }

    /* ======== EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice EIP-2612 permit function to approve spending via signed message
     * @dev Overrides ERC20 permit to add TOKEN_USER check for owner and pause protection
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
    ) public override requiresAuth onlyTokenUser(_owner) whenNotPaused {
        _permit(_owner, _spender, _value, _deadline, _v, _r, _s);
    }

    /**
     * @notice Mints new tokens to a specified address
     * @param _to The address to mint tokens to (must be TOKEN_USER)
     * @param _amount The amount of tokens to mint
     */
    function mint(address _to, uint256 _amount) external requiresAuth onlyTokenUser(_to) whenNotPaused {
        _mint(_to, _amount);
    }

    /**
     * @notice Burns tokens from a specified address
     * @param _from The address to burn tokens from
     * @param _amount The amount of tokens to burn
     */
    function burn(address _from, uint256 _amount) external requiresAuth onlyTokenUser(_from) whenNotPaused {
        _burn(_from, _amount);
    }
}
