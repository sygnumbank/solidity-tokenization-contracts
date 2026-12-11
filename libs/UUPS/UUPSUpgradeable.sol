// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {UUPSUpgradeableView} from './UUPSUpgradeableView.sol';

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title UUPSUpgradeable
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Standard UUPS implementation that extends UUPSUpgradeableView
 * and exposes the basic UUPS interface functions.
 * @dev Provides upgradeability logic for UUPS proxies, including initialization and upgrade authorization.
 * Combines initialization and UUPS upgrade logic for use behind an ERC1967Proxy.
 * UUPS (Universal Upgradeable Proxy Standard) is a proxy pattern where the upgrade logic resides in the implementation contract itself,
 * rather than in the proxy. This contract provides the base functionality for UUPS upgradeability, including checks to ensure
 * that upgrades are authorized and that the implementation contract is valid.
 */
abstract contract UUPSUpgradeable is UUPSUpgradeableView {
    /* ======== External/Public State-Changing Functions ======== */
    /**
     * @notice Upgrades the implementation and optionally executes a function call.
     * @param _newImplementation The address of the new implementation contract.
     * @param _data Optional memory to execute after the upgrade.
     */
    function upgradeToAndCall(
        address _newImplementation,
        bytes memory _data
    ) public onlyProxy {
        _upgradeToAndCall(_newImplementation, _data);
    }
}
