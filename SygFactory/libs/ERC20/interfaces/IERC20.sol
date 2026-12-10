// SPDX-License-Identifier: MIT
pragma solidity >=0.8.0;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title IERC20
 * @author SYGNUM AG - Blockchain team 3301
 * @dev Interface of the ERC-20 standard as defined in the ERC with extensions:
 *   1. EIP-2612 permit functionality for gasless approvals
 *   2. Standard metadata functions (name, symbol, decimals)
 *
 * This interface matches the implementation in ERC20.sol
 */
interface IERC20 {
    /* ========== EVENTS ========== */

    /**
     * @dev Emitted when `amount` tokens are moved from one account (`from`) to
     * another (`to`).
     *
     * Note that `amount` may be zero.
     */
    event Transfer(address indexed from, address indexed to, uint256 amount);

    /**
     * @dev Emitted when the allowance of a `spender` for an `owner` is set by
     * a call to {approve}. `amount` is the new allowance.
     */
    event Approval(address indexed owner, address indexed spender, uint256 amount);

    /* ========== STATE VARIABLES ========== */

    /**
     * @dev Returns the name of the token.
     * Part of the ERC20 optional metadata extension.
     */
    function name() external view returns (string memory);

    /**
     * @dev Returns the symbol of the token.
     * Part of the ERC20 optional metadata extension.
     */
    function symbol() external view returns (string memory);

    /**
     * @dev Returns the decimals places of the token.
     * Part of the ERC20 optional metadata extension.
     */
    function decimals() external view returns (uint8);

    /**
     * @dev Returns the value of tokens in existence.
     */
    function totalSupply() external view returns (uint256);

    /**
     * @dev Returns the value of tokens owned by `account`.
     */
    function balanceOf(address _account) external view returns (uint256);

    /**
     * @dev Returns the remaining number of tokens that `spender` will be
     * allowed to spend on behalf of `owner` through {transferFrom}. This is
     * zero by default.
     *
     * This value changes when {approve} or {transferFrom} are called.
     */
    function allowance(address _owner, address _spender) external view returns (uint256);

    /**
     * @dev Returns the current nonce for `owner`.
     * This value is used in EIP-2612 permit function and must be
     * included whenever a signature is generated.
     *
     * Every successful call to {permit} increases the owner's nonce by one,
     * preventing signature reuse.
     */
    function nonces(address _owner) external view returns (uint256);
    
    /* ========== FUNCTIONS ========== */

    /**
     * @dev Moves a `value` amount of tokens from the caller's account to `to`.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * Emits a {Transfer} event.
     */
    function transfer(address _to, uint256 _value) external returns (bool);

    /**
     * @dev Sets a `value` amount of tokens as the allowance of `spender` over the
     * caller's tokens.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * IMPORTANT: Beware that changing an allowance with this method brings the risk
     * that someone may use both the old and the new allowance by unfortunate
     * transaction ordering. One possible solution to mitigate this race
     * condition is to first reduce the spender's allowance to 0 and set the
     * desired value afterwards:
     * https://github.com/ethereum/EIPs/issues/20#issuecomment-263524729
     *
     * Emits an {Approval} event.
     */
    function approve(address _spender, uint256 _value) external returns (bool);

    /**
     * @dev Moves a `value` amount of tokens from `from` to `to` using the
     * allowance mechanism. `value` is then deducted from the caller's
     * allowance.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * Emits a {Transfer} event.
     */
    function transferFrom(address _from, address _to, uint256 _value) external returns (bool);

    /**
     * @dev EIP-2612 permit function to approve token spending with a signature
     * instead of msg.sender calling approve directly.
     *
     * Sets `value` as the allowance of `spender` over `owner`'s tokens,
     * given `owner`'s signed approval.
     *
     * Requirements:
     * - `deadline` must not have expired
     * - `v`, `r` and `s` must form a valid secp256k1 signature from `owner`
     * - The signature must use the current nonce of `owner` (see {nonces})
     *
     * Emits an {Approval} event.
     */
    function permit(
        address _owner,
        address _spender,
        uint256 _value,
        uint256 _deadline,
        uint8 _v,
        bytes32 _r,
        bytes32 _s
    ) external;
}