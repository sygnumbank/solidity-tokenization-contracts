// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {SygToken} from "../contracts/SygToken.sol";
import {ChainlinkDataFeed} from "../contracts/ChainlinkDataFeed.sol";
import {TestHelper, MockSygFactory} from "./TestHelper.sol";
import {UUPSProxy} from "apps/UUPSProxy/contracts/UUPSProxy.sol";
import {AggregatorV3Interface} from "libs/external/chainlink-local/src/data-feeds/interfaces/AggregatorV3Interface.sol";

/**
 * @title MockChainlinkAggregator
 * @notice Mock Chainlink aggregator for testing
 */
contract MockChainlinkAggregator is AggregatorV3Interface {
    int256 private price;
    uint8 private _decimals;
    string private _description;
    uint80 private _roundId;
    uint256 private _updatedAt;

    constructor(int256 _price, uint8 decimals_, string memory description_) {
        price = _price;
        _decimals = decimals_;
        _description = description_;
        _roundId = 1;
        _updatedAt = block.timestamp;
    }

    function decimals() external view returns (uint8) {
        return _decimals;
    }

    function description() external view returns (string memory) {
        return _description;
    }

    function version() external pure returns (uint256) {
        return 1;
    }

    function getRoundData(uint80)
        external
        pure
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound)
    {
        return (0, 0, 0, 0, 0);
    }

    function latestRoundData()
        external
        view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound)
    {
        return (_roundId, price, 0, _updatedAt, _roundId);
    }

    function setPrice(int256 _price) external {
        price = _price;
    }

    function setRoundData(uint80 roundId_, uint256 updatedAt_) external {
        _roundId = roundId_;
        _updatedAt = updatedAt_;
    }
}

/**
 * @title MockBundleAggregator
 * @notice Mock Chainlink bundle aggregator for testing IBundleAggregatorProxy interface
 */
contract MockBundleAggregator {
    int256 private _price;
    uint8[] private _decimals;
    string private _description;
    uint256 private _timestamp;

    constructor(int256 price_, uint8 decimals_, string memory description_) {
        _price = price_;
        // Bundle feeds require at least 4 decimals (for multi-element bundles)
        _decimals = new uint8[](4);
        _decimals[0] = decimals_;
        _decimals[1] = decimals_;
        _decimals[2] = decimals_;
        _decimals[3] = decimals_;
        _description = description_;
        _timestamp = block.timestamp;
    }

    function latestBundle() external view returns (bytes memory) {
        return abi.encode(_price);
    }

    function bundleDecimals() external view returns (uint8[] memory) {
        return _decimals;
    }

    function latestBundleTimestamp() external view returns (uint256) {
        return _timestamp;
    }

    function description() external view returns (string memory) {
        return _description;
    }

    function version() external pure returns (uint256) {
        return 1;
    }

    // IBundleAggregatorProxy specific functions (not used in our implementation but part of interface)
    function proposedAggregator() external pure returns (address) {
        return address(0);
    }

    function confirmAggregator(address) external {}

    function aggregator() external pure returns (address) {
        return address(0);
    }

    // Test helpers
    function setPrice(int256 price_) external {
        _price = price_;
    }

    function setTimestamp(uint256 timestamp_) external {
        _timestamp = timestamp_;
    }

    function setDecimals(uint8[] memory decimals_) external {
        _decimals = decimals_;
    }
}

contract ChainlinkDataFeedTest is TestHelper {
    SygToken public sygToken;
    MockSygFactory public mockFactory;
    MockChainlinkAggregator public mockOracle;
    address public operator;

    function setUp() public {
        mockFactory = new MockSygFactory();
        operator = address(0x999);

        // Deploy implementation
        SygToken implementation = new SygToken();

        // Prepare initialization data
        bytes memory initData = abi.encodeWithSelector(
            SygToken.initialize.selector,
            "Test Token",
            "TST",
            18,
            "https://example.com/token",
            address(mockFactory)
        );

        // Deploy proxy with initialization
        UUPSProxy proxy = new UUPSProxy(address(implementation), initData);
        sygToken = SygToken(address(proxy));

        // Setup token info and roles
        uint16[] memory groupIds = new uint16[](1);
        groupIds[0] = 1;
        mockFactory.setTokenInfo(address(sygToken), groupIds, 0);

        // Setup operator role for testing
        vm.prank(address(sygToken));
        mockFactory.setOperator(operator, 1, true);

        // Deploy mock oracle
        mockOracle = new MockChainlinkAggregator(
            100000000, // $1.00 with 8 decimals
            8,
            "ETH / USD"
        );
    }

    /* ======== UPDATE PRICEFEED ORACLE ADDRESS TESTS ======== */

    function test_UpdatePricefeedOracleAddress_SucceedsWithValidAddress() public {
        vm.prank(operator);
        vm.expectEmit(true, true, false, true);
        emit ChainlinkDataFeed.PriceFeedOracleUpdated(address(0), address(mockOracle));
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        assertEq(sygToken.getPriceFeedOracleAddress(), address(mockOracle));
    }

    function test_UpdatePricefeedOracleAddress_SucceedsWithZeroAddress() public {
        // First set an oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Then set to zero (disable oracle)
        vm.prank(operator);
        vm.expectEmit(true, true, false, true);
        emit ChainlinkDataFeed.PriceFeedOracleUpdated(address(mockOracle), address(0));
        sygToken.updatePricefeedOracleAddress(address(0));

        assertEq(sygToken.getPriceFeedOracleAddress(), address(0));
    }

    function test_UpdatePricefeedOracleAddress_RevertsWhenCallerNotAuthorized() public {
        vm.prank(TEST_USER);
        vm.expectRevert(); // Will revert due to requiresAuth
        sygToken.updatePricefeedOracleAddress(address(mockOracle));
    }

    function test_UpdatePricefeedOracleAddress_SucceedsWhenPaused() public {
        // Setup pauser role
        vm.prank(address(sygToken));
        mockFactory.setPauser(operator, 1, true);

        // Pause contract
        vm.prank(operator);
        sygToken.pause();

        // Update oracle while paused - should succeed
        vm.prank(operator);
        vm.expectEmit(true, true, false, true);
        emit ChainlinkDataFeed.PriceFeedOracleUpdated(address(0), address(mockOracle));
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Verify oracle was updated
        assertEq(sygToken.getPriceFeedOracleAddress(), address(mockOracle));
    }

    function test_UpdatePricefeedOracleAddress_CanDisableOracleWhenPaused() public {
        // Setup pauser role
        vm.prank(address(sygToken));
        mockFactory.setPauser(operator, 1, true);

        // First set an oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Pause contract
        vm.prank(operator);
        sygToken.pause();

        // Disable oracle while paused - should succeed
        vm.prank(operator);
        vm.expectEmit(true, true, false, true);
        emit ChainlinkDataFeed.PriceFeedOracleUpdated(address(mockOracle), address(0));
        sygToken.updatePricefeedOracleAddress(address(0));

        // Verify oracle was disabled
        assertEq(sygToken.getPriceFeedOracleAddress(), address(0));
    }

    function test_UpdatePricefeedOracleAddress_RevertsWhenSettingSameAddress() public {
        // First set an oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Try to set the same oracle again
        vm.prank(operator);
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.SameOracleAddress.selector, address(mockOracle)));
        sygToken.updatePricefeedOracleAddress(address(mockOracle));
    }

    function test_UpdatePricefeedOracleAddress_RevertsWhenSettingSameZeroAddress() public {
        // Oracle is already address(0) by default
        assertEq(sygToken.getPriceFeedOracleAddress(), address(0));

        // Try to set address(0) again
        vm.prank(operator);
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.SameOracleAddress.selector, address(0)));
        sygToken.updatePricefeedOracleAddress(address(0));
    }

    /* ======== GET PRICE TESTS (V3 ORACLE) ======== */

    function test_GetPrice_ReturnsCorrectPriceAndTimestamp() public {
        // Set oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Get price
        (int256 price, uint256 updatedAt) = sygToken.getPrice();
        assertEq(price, 100000000); // $1.00 with 8 decimals
        assertEq(updatedAt, block.timestamp);
    }

    function test_GetPrice_RevertsWhenOracleNotSet() public {
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(0)));
        sygToken.getPrice();
    }

    function test_GetPrice_WorksAfterOracleUpdate() public {
        // Set initial oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Update price in oracle
        mockOracle.setPrice(200000000); // $2.00

        // Get updated price
        (int256 price,) = sygToken.getPrice();
        assertEq(price, 200000000);
    }

    function test_GetPrice_RevertsOnIncompleteRound() public {
        // Set oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Set updatedAt to 0 (incomplete round)
        mockOracle.setRoundData(1, 0);

        // Should revert with IncompleteRound
        vm.expectRevert(ChainlinkDataFeed.IncompleteRound.selector);
        sygToken.getPrice();
    }

    function test_GetPrice_RevertsOnNegativePrice() public {
        // Set oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Set negative price
        mockOracle.setPrice(-100);
        mockOracle.setRoundData(1, block.timestamp);

        // Should revert with InvalidPrice
        vm.expectRevert(ChainlinkDataFeed.InvalidPrice.selector);
        sygToken.getPrice();
    }

    function test_GetPrice_RevertsOnZeroPrice() public {
        // Set oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Set zero price
        mockOracle.setPrice(0);
        mockOracle.setRoundData(1, block.timestamp);

        // Should revert with InvalidPrice
        vm.expectRevert(ChainlinkDataFeed.InvalidPrice.selector);
        sygToken.getPrice();
    }

    function test_GetPrice_RevertsWhenBundleOracleIsConfigured() public {
        // Deploy bundle oracle
        MockBundleAggregator bundleOracle = new MockBundleAggregator(100000000, 8, "ETH / USD Bundle");

        // Set bundle oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        // getPrice should revert because a bundle oracle is configured
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(bundleOracle)));
        sygToken.getPrice();
    }

    function test_GetPrice_ReturnsUpdatedAtTimestamp() public {
        // Set oracle with specific timestamp
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        uint256 specificTimestamp = 1700000000;
        mockOracle.setRoundData(1, specificTimestamp);

        (, uint256 updatedAt) = sygToken.getPrice();
        assertEq(updatedAt, specificTimestamp);
    }

    /* ======== GET BUNDLE DATA TESTS ======== */

    function test_GetBundleData_ReturnsCorrectDataAndTimestamp() public {
        // Deploy bundle oracle
        MockBundleAggregator bundleOracle = new MockBundleAggregator(100000000, 8, "ETH / USD Bundle");

        // Set bundle oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        // Get bundle data
        (bytes memory bundleData, uint256 updatedAt) = sygToken.getBundleData();

        // Decode and verify
        int256 price = abi.decode(bundleData, (int256));
        assertEq(price, 100000000);
        assertEq(updatedAt, block.timestamp);
    }

    function test_GetBundleData_RevertsWhenOracleNotSet() public {
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(0)));
        sygToken.getBundleData();
    }

    function test_GetBundleData_RevertsWhenV3OracleIsConfigured() public {
        // Set V3 oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // getBundleData should revert because a V3 oracle is configured
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(mockOracle)));
        sygToken.getBundleData();
    }

    function test_GetBundleData_ReturnsZeroPrice() public {
        // Deploy bundle oracle with zero price
        MockBundleAggregator bundleOracle = new MockBundleAggregator(0, 8, "ETH / USD Bundle");

        // Set bundle oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        // Should succeed (no price validation for bundles)
        (bytes memory bundleData,) = sygToken.getBundleData();
        int256 price = abi.decode(bundleData, (int256));
        assertEq(price, 0);
    }

    function test_GetBundleData_ReturnsNegativePrice() public {
        // Deploy bundle oracle
        MockBundleAggregator bundleOracle = new MockBundleAggregator(100000000, 8, "ETH / USD Bundle");

        // Set bundle oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        // Set negative price
        bundleOracle.setPrice(-100);

        // Should succeed (no price validation for bundles)
        (bytes memory bundleData,) = sygToken.getBundleData();
        int256 price = abi.decode(bundleData, (int256));
        assertEq(price, -100);
    }

    function test_GetBundleData_ReturnsUpdatedAtTimestamp() public {
        // Deploy bundle oracle
        MockBundleAggregator bundleOracle = new MockBundleAggregator(100000000, 8, "ETH / USD Bundle");

        // Set bundle oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        uint256 specificTimestamp = 1700000000;
        bundleOracle.setTimestamp(specificTimestamp);

        (, uint256 updatedAt) = sygToken.getBundleData();
        assertEq(updatedAt, specificTimestamp);
    }

    /* ======== GET PRICEFEED DECIMALS TESTS ======== */

    function test_GetPriceFeedDecimals_ReturnsCorrectDecimals() public {
        // Set oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Get decimals array
        uint8[] memory decimals = sygToken.getPriceFeedDecimals();
        assertEq(decimals.length, 1);
        assertEq(decimals[0], 8);
    }

    function test_GetPriceFeedDecimals_RevertsWhenOracleNotSet() public {
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(0)));
        sygToken.getPriceFeedDecimals();
    }

    function test_GetPriceFeedDecimals_BundleFeed_ReturnsDecimalsArray() public {
        // Deploy bundle oracle
        MockBundleAggregator bundleOracle = new MockBundleAggregator(100000000, 18, "ETH / USD Bundle");

        // Set bundle oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        // Get decimals - should return full bundleDecimals array
        uint8[] memory decimals = sygToken.getPriceFeedDecimals();
        assertEq(decimals.length, 4); // MockBundleAggregator creates 4-element array
        assertEq(decimals[0], 18);
    }

    function test_GetPriceFeedDecimals_BundleFeed_ReturnsEmptyArray() public {
        // Deploy bundle oracle
        MockBundleAggregator bundleOracle = new MockBundleAggregator(100000000, 8, "ETH / USD Bundle");

        // Set bundle oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        // Set empty decimals array
        uint8[] memory emptyDecimals = new uint8[](0);
        bundleOracle.setDecimals(emptyDecimals);

        // Should succeed and return empty array (no validation)
        uint8[] memory decimals = sygToken.getPriceFeedDecimals();
        assertEq(decimals.length, 0);
    }

    /* ======== GET PRICEFEED DESCRIPTION TESTS ======== */

    function test_GetPriceFeedDescription_ReturnsCorrectDescription() public {
        // Set oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Get description
        string memory desc = sygToken.getPriceFeedDescription();
        assertEq(desc, "ETH / USD");
    }

    function test_GetPriceFeedDescription_RevertsWhenOracleNotSet() public {
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(0)));
        sygToken.getPriceFeedDescription();
    }

    function test_GetPriceFeedDescription_BundleFeed_ReturnsDescription() public {
        // Deploy bundle oracle
        MockBundleAggregator bundleOracle = new MockBundleAggregator(100000000, 8, "BTC / USD Bundle");

        // Set bundle oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        // Get description - both interfaces have description()
        string memory desc = sygToken.getPriceFeedDescription();
        assertEq(desc, "BTC / USD Bundle");
    }

    /* ======== INTEGRATION TESTS ======== */

    function test_Integration_FullOracleWorkflow() public {
        // Deploy second oracle with different values
        MockChainlinkAggregator oracle2 = new MockChainlinkAggregator(
            150000000, // $1.50
            18,
            "BTC / USD"
        );

        // Set first oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Verify first oracle data
        (int256 price1,) = sygToken.getPrice();
        assertEq(price1, 100000000);
        uint8[] memory decimals1 = sygToken.getPriceFeedDecimals();
        assertEq(decimals1[0], 8);
        assertEq(sygToken.getPriceFeedDescription(), "ETH / USD");

        // Update to second oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(oracle2));

        // Verify second oracle data
        (int256 price2,) = sygToken.getPrice();
        assertEq(price2, 150000000);
        uint8[] memory decimals2 = sygToken.getPriceFeedDecimals();
        assertEq(decimals2[0], 18);
        assertEq(sygToken.getPriceFeedDescription(), "BTC / USD");

        // Disable oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(0));

        // Verify all functions revert
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(0)));
        sygToken.getPrice();

        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(0)));
        sygToken.getBundleData();

        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(0)));
        sygToken.getPriceFeedDecimals();

        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(0)));
        sygToken.getPriceFeedDescription();
    }

    /* ======== INTERFACE DETECTION TESTS ======== */

    function test_InterfaceDetection_V3OracleDetectedCorrectly() public {
        // Set V3 oracle (does NOT implement bundleDecimals)
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // getPrice should work
        (int256 price,) = sygToken.getPrice();
        assertEq(price, 100000000);

        // getBundleData should revert
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(mockOracle)));
        sygToken.getBundleData();
    }

    function test_InterfaceDetection_BundleOracleDetectedCorrectly() public {
        // Deploy bundle oracle
        MockBundleAggregator bundleOracle = new MockBundleAggregator(222222222, 8, "Bundle Feed");

        // Set bundle oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        // getBundleData should work
        (bytes memory bundleData,) = sygToken.getBundleData();
        int256 bundlePrice = abi.decode(bundleData, (int256));
        assertEq(bundlePrice, 222222222);

        // getPrice should revert
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(bundleOracle)));
        sygToken.getPrice();
    }

    /* ======== ORACLE SWITCHING TESTS ======== */

    function test_UpdatePricefeedOracleAddress_SwitchFromV3ToBundle() public {
        // Start with V3 oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // Verify V3 data
        (int256 v3Price,) = sygToken.getPrice();
        assertEq(v3Price, 100000000);
        uint8[] memory v3Decimals = sygToken.getPriceFeedDecimals();
        assertEq(v3Decimals[0], 8);
        assertEq(sygToken.getPriceFeedDescription(), "ETH / USD");

        // Deploy and switch to bundle oracle
        MockBundleAggregator bundleOracle = new MockBundleAggregator(200000000, 18, "ETH / USD Bundle");

        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        // getPrice should now revert
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(bundleOracle)));
        sygToken.getPrice();

        // getBundleData should now work
        (bytes memory bundleData,) = sygToken.getBundleData();
        int256 bundlePrice = abi.decode(bundleData, (int256));
        assertEq(bundlePrice, 200000000);
        uint8[] memory bundleDecimals = sygToken.getPriceFeedDecimals();
        assertEq(bundleDecimals[0], 18);
        assertEq(sygToken.getPriceFeedDescription(), "ETH / USD Bundle");
    }

    function test_UpdatePricefeedOracleAddress_SwitchFromBundleToV3() public {
        // Deploy and start with bundle oracle
        MockBundleAggregator bundleOracle = new MockBundleAggregator(200000000, 18, "ETH / USD Bundle");

        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(bundleOracle));

        // Verify bundle data
        (bytes memory bundleData,) = sygToken.getBundleData();
        int256 bundlePrice = abi.decode(bundleData, (int256));
        assertEq(bundlePrice, 200000000);
        uint8[] memory bundleDecimals = sygToken.getPriceFeedDecimals();
        assertEq(bundleDecimals[0], 18);

        // Switch to V3 oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // getBundleData should now revert
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(mockOracle)));
        sygToken.getBundleData();

        // getPrice should now work
        (int256 v3Price,) = sygToken.getPrice();
        assertEq(v3Price, 100000000);
        uint8[] memory v3Decimals = sygToken.getPriceFeedDecimals();
        assertEq(v3Decimals[0], 8);
        assertEq(sygToken.getPriceFeedDescription(), "ETH / USD");
    }

    /* ======== V3 FULL INTEGRATION TEST ======== */

    function test_AggregatorV3_FullIntegration() public {
        // Set V3 oracle
        vm.prank(operator);
        sygToken.updatePricefeedOracleAddress(address(mockOracle));

        // getPrice works through V3 path
        (int256 price, uint256 updatedAt) = sygToken.getPrice();
        assertEq(price, 100000000);
        assertGt(updatedAt, 0);

        // getPriceFeedDecimals works through V3 path
        uint8[] memory decimals = sygToken.getPriceFeedDecimals();
        assertEq(decimals.length, 1);
        assertEq(decimals[0], 8);

        // getPriceFeedDescription works with V3
        string memory desc = sygToken.getPriceFeedDescription();
        assertEq(desc, "ETH / USD");

        // getBundleData correctly rejects V3 oracle
        vm.expectRevert(abi.encodeWithSelector(ChainlinkDataFeed.InvalidOracle.selector, address(mockOracle)));
        sygToken.getBundleData();
    }
}
