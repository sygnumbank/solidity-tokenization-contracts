// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {PermissionedCore} from "libs/Permissioned/PermissionedCore.sol";
import {UUPSNotUpgradeable} from "libs/UUPS/UUPSNotUpgradeable.sol";
import {FundRecoveryCore} from "libs/FundRecovery/FundRecoveryCore.sol";
import {ISygDestroyedImplementation} from "./interfaces/ISygDestroyedImplementation.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title SygTokenDestroyed
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Implementation contract for destroyed tokens that only allows fund recovery
 * @dev This contract is used as the implementation when a token is destroyed.
 *      It provides minimal functionality to recover any remaining funds.
 *      Once upgraded to this implementation, the contract can NEVER be upgraded again.
 *      No explicit initialization is needed as this contract is designed to be upgraded from SygToken,
 *      which already has the permission manager state configured.
 *      The permission manager address is preserved during the upgrade because PermissionedCore uses
 *      the Slot storage pattern with a dedicated storage slot (ERC-7201), ensuring no storage conflicts.
 *      This allows the requiresAuth modifier on recoverFunds to work correctly after the upgrade.
 *      Inherits from UUPSNotUpgradeable to expose the IMPLEMENTATION_SLOT for UUPS compatibility
 *      while explicitly preventing any upgrade capability.
 */
contract SygTokenDestroyed is PermissionedCore, UUPSNotUpgradeable, FundRecoveryCore, ISygDestroyedImplementation {
    /* ======== EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Recovers funds from the contract
     * @dev If _token is address(0), recovers native token (ETH), else recovers ERC20 tokens
     * Since _loadApplicablePermissionGroups defaults to 0. This function can only be called by authorized users on group 0.
     * For ERC-20 tokens, the emitted amounts include both the requested amount and the actual amount received,
     * which may differ for fee-on-transfer tokens.
     * @param _token The token address (zero for native)
     * @param _to The recipient address
     * @param _amount The amount to recover (in wei for native ETH, in token's smallest unit for ERC-20)
     */
    function recoverFunds(address _token, address payable _to, uint256 _amount) external requiresAuth {
        _recoverFunds(_token, _to, _amount);
    }

    /* ======== VIEW FUNCTIONS ======== */

    /**
     * @notice Marker function to identify SygTokenDestroyed implementations
     * @dev This function provides a reliable way to check if a contract is a SygTokenDestroyed implementation.
     * @return True, indicating this is a SygTokenDestroyed implementation
     */
    function isSygTokenDestroyedImplementation() external pure returns (bool) {
        return true;
    }

    /* ======== FALLBACK FUNCTIONS ======== */

    /**
     * @notice Fallback function to reject all unintended calls to the destroyed contract
     * @dev This function catches any calls that don't match existing function signatures,
     *      including invalid function calls with or without ETH transfers. By reverting with
     *      ContractDestroyed, it ensures no unintended interactions can occur with a destroyed
     *      token contract. The payable modifier allows it to handle ETH transfers that come
     *      with invalid call data, but the revert ensures such transfers are rejected.
     */
    fallback() external payable {
        revert ContractDestroyed();
    }
}