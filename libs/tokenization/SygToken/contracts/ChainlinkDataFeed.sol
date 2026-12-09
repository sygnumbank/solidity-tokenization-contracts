// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {AggregatorV3Interface} from "libs/external/chainlink-local/src/data-feeds/interfaces/AggregatorV3Interface.sol";
import {IBundleAggregatorProxy} from
    "libs/external/chainlink-evm/contracts/src/v0.8/data-feeds/interfaces/IBundleAggregatorProxy.sol";
import {PausableCore} from "libs/Pausable/PausableCore.sol";
import {PermissionedCore} from "libs/Permissioned/PermissionedCore.sol";
import {StorageLayout} from "./storage/StorageLayout.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title ChainlinkDataFeed
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Contract for interacting with Chainlink price feed oracles
 * @dev Provides type-safe functions to fetch price data from AggregatorV3Interface or bundle data from
 *      IBundleAggregatorProxy. Consumers must call the correct function for the configured oracle type.
 */
abstract contract ChainlinkDataFeed is StorageLayout, PausableCore, PermissionedCore {
    /* ======== ERRORS ======== */

    error InvalidOracle(address _oracleAddress);
    error IncompleteRound();
    error InvalidPrice();
    error SameOracleAddress(address _oracleAddress);

    /* ======== EVENTS ======== */

    event PriceFeedOracleUpdated(address indexed previousOracle, address indexed newOracle);

    /* ======== EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Updates the price feed oracle address
     * @dev Can be set to zero to disable price feed.
     * @param _newPriceFeedOracleAddress The new oracle address (can be zero)
     */
    function updatePricefeedOracleAddress(address _newPriceFeedOracleAddress) external requiresAuth {
        address _previousOracle = getPriceFeedOracleAddress;
        if (_previousOracle == _newPriceFeedOracleAddress) {
            revert SameOracleAddress(_newPriceFeedOracleAddress);
        }
        getPriceFeedOracleAddress = _newPriceFeedOracleAddress;
        emit PriceFeedOracleUpdated(_previousOracle, _newPriceFeedOracleAddress);
    }

    /* ======== EXTERNAL/PUBLIC VIEW/PURE FUNCTIONS ======== */

    /**
     * @notice Gets the latest asset price from an AggregatorV3Interface oracle
     * @dev Only works when the configured oracle is an AggregatorV3Interface (not a bundle feed).
     *      Reverts with InvalidOracle if oracle is not set or is a bundle aggregator.
     * @return _price The latest price as int256 (guaranteed positive)
     * @return _updatedAt The timestamp of the last price update
     */
    function getPrice() external view returns (int256 _price, uint256 _updatedAt) {
        if (getPriceFeedOracleAddress == address(0) || _isBundleAggregator(getPriceFeedOracleAddress)) {
            revert InvalidOracle(getPriceFeedOracleAddress);
        }

        (, _price,, _updatedAt,) = AggregatorV3Interface(getPriceFeedOracleAddress).latestRoundData();

        if (_updatedAt == 0) {
            revert IncompleteRound();
        }

        if (_price <= 0) {
            revert InvalidPrice();
        }
    }

    /**
     * @notice Gets the latest bundle data from an IBundleAggregatorProxy oracle
     * @dev Only works when the configured oracle is an IBundleAggregatorProxy (not a V3 price feed).
     *      Reverts with InvalidOracle if oracle is not set or is an AggregatorV3Interface.
     *      The returned bytes are an opaque payload whose schema depends on the specific feed being queried.
     *      The caller is responsible for decoding the payload according to that feed's documentation.
     * @return _bundleData The raw bundle data bytes
     * @return _updatedAt The timestamp of the last bundle update
     */
    function getBundleData() external view returns (bytes memory _bundleData, uint256 _updatedAt) {
        if (getPriceFeedOracleAddress == address(0) || !_isBundleAggregator(getPriceFeedOracleAddress)) {
            revert InvalidOracle(getPriceFeedOracleAddress);
        }

        IBundleAggregatorProxy _bundleFeed = IBundleAggregatorProxy(getPriceFeedOracleAddress);
        _updatedAt = _bundleFeed.latestBundleTimestamp();
        _bundleData = _bundleFeed.latestBundle();
    }

    /**
     * @notice Gets the number of decimals for the price feed
     * @dev Automatically detects if the oracle is an AggregatorV3Interface or IBundleAggregatorProxy
     * @dev For AggregatorV3Interface, returns a single-element array
     * @dev For IBundleAggregatorProxy, returns the bundleDecimals() array as-is
     * @dev Reverts if oracle address is zero
     * @return _decimals The decimals array
     */
    function getPriceFeedDecimals() external view returns (uint8[] memory) {
        if (getPriceFeedOracleAddress == address(0)) {
            revert InvalidOracle(address(0));
        }

        if (_isBundleAggregator(getPriceFeedOracleAddress)) {
            return IBundleAggregatorProxy(getPriceFeedOracleAddress).bundleDecimals();
        }

        uint8[] memory _decimals = new uint8[](1);
        _decimals[0] = AggregatorV3Interface(getPriceFeedOracleAddress).decimals();
        return _decimals;
    }

    /**
     * @notice Gets the description of the price feed
     * @dev Works with both AggregatorV3Interface and IBundleAggregatorProxy (both have description())
     * @dev Reverts if oracle address is zero
     * @return The description string
     */
    function getPriceFeedDescription() external view returns (string memory) {
        if (getPriceFeedOracleAddress == address(0)) {
            revert InvalidOracle(address(0));
        }

        AggregatorV3Interface _priceFeed = AggregatorV3Interface(getPriceFeedOracleAddress);
        return _priceFeed.description();
    }

    /* ======== PRIVATE VIEW/PURE FUNCTIONS ======== */

    /**
     * @notice Checks if the oracle address implements IBundleAggregatorProxy
     * @dev Uses try/catch on bundleDecimals() to detect bundle interface
     * @param _oracleAddress The oracle address to check
     * @return True if the oracle implements IBundleAggregatorProxy
     */
    function _isBundleAggregator(address _oracleAddress) private view returns (bool) {
        try IBundleAggregatorProxy(_oracleAddress).bundleDecimals() returns (uint8[] memory) {
            return true;
        } catch {
            return false;
        }
    }
}
