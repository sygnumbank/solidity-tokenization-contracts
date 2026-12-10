// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {IERC20} from "libs/ERC20/interfaces/IERC20.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title FundRecoveryCore
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Core fund recovery implementation for recovering native tokens and ERC20 tokens
 * @dev This library provides the core logic for recovering funds from contracts.
 *      It handles both native tokens (ETH) and ERC20 tokens, including fee-on-transfer tokens.
 *      Contracts inheriting from this can call the internal _recoverFunds function.
 */
abstract contract FundRecoveryCore {
    /* ======== ERRORS ======== */

    error TransferFailed();

    /* ======== EVENTS ======== */

    event FundsRecovered(address indexed token, address indexed to, uint256 requestedAmount, uint256 actualAmountReceived);

    /* ======== INTERNAL STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Recovers funds from the contract
     * @dev If _token is address(0), recovers native token (ETH), else recovers ERC20 tokens
     * For ERC-20 tokens, the emitted amounts include both the requested amount and the actual amount received,
     * which may differ for fee-on-transfer tokens.
     * @param _token The token address (zero for native)
     * @param _to The recipient address
     * @param _amount The amount to recover (in wei for native ETH, in token's smallest unit for ERC-20)
     */
    function _recoverFunds(address _token, address payable _to, uint256 _amount) internal {
        bool _success;
        uint256 _actualAmountReceived;

        if (_token == address(0)) {
            // Recover native token (ETH)
            (_success,) = _to.call{value: _amount}("");
            if (!_success) {
                revert TransferFailed();
            }
            _actualAmountReceived = _amount;
        } else {
            // Recover ERC20 token
            // Measure actual amount received for fee-on-transfer tokens
            IERC20 _tokenContract = IERC20(_token);
            uint256 _balanceBefore = _tokenContract.balanceOf(_to);

            // Use low-level call to handle all token types:
            // - Tokens that revert
            // - Tokens that return false
            // - Non-standard tokens that don't return a value (like USDT)
            bytes memory _returndata;
            // solhint-disable-next-line avoid-low-level-calls
            (_success, _returndata) = _token.call(
                abi.encodeWithSelector(IERC20.transfer.selector, _to, _amount)
            );
            // Check if call succeeded and validate return data
            // Success means: call succeeded AND (no return data OR return data decodes to true)
            if (!_success || (_returndata.length > 0 && !abi.decode(_returndata, (bool)))) {
                revert TransferFailed();
            }

            uint256 _balanceAfter = _tokenContract.balanceOf(_to);

            _actualAmountReceived = _balanceAfter - _balanceBefore;
        }

        emit FundsRecovered(_token, _to, _amount, _actualAmountReceived);
    }
}
