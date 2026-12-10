// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title StorageLayoutV1
 * @notice Version 1 of storage layout for SygToken
 * @dev CRITICAL: Once deployed, NEVER modify this contract!
 */
abstract contract StorageLayoutV1 {
    /*/////     SygToken Storage     /////*/

    // Token state management
    string public getTokenURI;

    // Price feed oracle integration
    address public getPriceFeedOracleAddress;
}
