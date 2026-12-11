// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title UUPSUpgradeableChecker
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Utility library to check if a contract address implements the UUPS Upgradeable interface
 * @dev This library checks for the presence of UUPS-specific functions that indicate
 *      a contract is UUPS upgradeable. Only view functions are checked to avoid issues
 *      with access control modifiers on upgrade functions.
 */
library UUPSUpgradeableChecker {
    /**
     * @notice Checks if a contract address implements the UUPS Upgradeable interface
     * @dev Verifies the presence of UUPS-specific functions through staticcall.
     * @param _contractAddress The address to check
     * @return isUUPSUpgradeable True if the address implements the UUPS Upgradeable interface, false otherwise
     */
    function isUUPSUpgradeable(
        address _contractAddress
    ) internal view returns (bool) {
        if (_contractAddress == address(0)) {
            return false;
        }

        if (_contractAddress.code.length == 0) {
            return false;
        }

        return _checkUUPSUpgradeableFunctions(_contractAddress);
    }

    /**
     * @notice Checks if a contract implements the UUPS Upgradeable interface through staticcall verification
     * @dev Verifies the presence of proxiableUUID() view function which is required for UUPS
     * @param _contractAddress The address to check
     * @return hasUUPSUpgradeableFunctions True if UUPS Upgradeable functions are present, false otherwise
     */
    function _checkUUPSUpgradeableFunctions(
        address _contractAddress
    ) private view returns (bool hasUUPSUpgradeableFunctions) {
        // Check proxiableUUID() - this is the key function that identifies UUPS upgradeable contracts
        (bool _okProxiableUUID, bytes memory _proxiableUUIDData) = _contractAddress
            .staticcall(abi.encodeWithSignature("proxiableUUID()"));
        if (!_okProxiableUUID || _proxiableUUIDData.length < 32) return false;

        return true;
    }
}