// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {ERC20Checker} from "libs/ERC20/utils/ERC20Checker.sol";
import {UUPSUpgradeableChecker} from "libs/UUPS/utils/UUPSUpgradeableChecker.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title SygTokenChecker
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Utility library to check if a contract address implements the SygToken interface
 * @dev This library checks for SygToken-specific functions and uses ERC20Checker for ERC20 compliance
 *      and UUPSUpgradeableChecker for UUPS upgradeability verification.
 *      
 *      The checker verifies SygToken functions required for TokenManager integration:
 *      - UUPS upgradeability (via UUPSUpgradeableChecker)
 *      - ERC20 compliance (via ERC20Checker)
 *      
 *      Note: Individual SygToken functions (mint, burn, etc.) are not checked via staticcall
 *      because they have requiresAuth modifiers that will always fail for unauthorized callers.
 *      Instead, we rely on the presence of permission manager + ERC20 compliance as sufficient
 *      indicators of a valid SygToken implementation.
 */
library SygTokenChecker {
    /**
     * @notice Checks if a contract address implements the SygToken interface
     * @dev Checks for SygToken-specific functions and ERC20 compliance.
     * @param _tokenAddress The address to check
     * @return isValidSygToken True if the address implements the SygToken interface, false otherwise
     */
    function isSygToken(
        address _tokenAddress
    ) internal view returns (bool isValidSygToken) {
        // Check if address contains code (this also covers address(0))
        if (_tokenAddress.code.length == 0) {
            return false;
        }

        // Check ERC20 compliance
        if (!ERC20Checker.isERC20(_tokenAddress)) {
            return false;
        }

        // Check UUPS upgradeability
        if (!UUPSUpgradeableChecker.isUUPSUpgradeable(_tokenAddress)) {
            return false;
        }

        // Check SygToken-specific functions
        return _checkSygTokenFunctions(_tokenAddress);
    }

    /**
     * @notice Checks if a contract implements the SygToken interface through staticcall verification
     * @dev Verifies the presence of SygToken-specific marker function
     * @param _tokenAddress The address to check
     * @return hasSygTokenFunctions True if SygToken functions are present, false otherwise
     */
    function _checkSygTokenFunctions(
        address _tokenAddress
    ) private view returns (bool hasSygTokenFunctions) {
        // Check isSygTokenImplementation() marker function
        // This is a non-reverting view function that returns true for valid SygToken implementations
        (bool _success, bytes memory _returnData) = _tokenAddress
            .staticcall(abi.encodeWithSignature("isSygTokenImplementation()"));

        // Validate call succeeded and return data is exactly 32 bytes (valid ABI-encoded bool)
        if (!_success || _returnData.length != 32) {
            return false;
        }

        // Decode and verify the function returns true
        bool _isImplementation = abi.decode(_returnData, (bool));
        return _isImplementation;
    }
}