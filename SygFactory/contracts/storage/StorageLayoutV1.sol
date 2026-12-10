// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title StorageLayoutV1
 * @notice Version 1 of storage layout for SygFactory
 * @dev CRITICAL: Once deployed, NEVER modify this contract!
 */
abstract contract StorageLayoutV1 {

    /* ======== CONSTANTS ======== */

    uint16 internal constant DEFAULT_GROUP = 0;

    /* ======== ENUMS ======== */

    enum Role {
        MINTER_BURNER,     // 0
        OPERATOR,          // 1
        PAUSER,            // 2
        PLATFORM_ADMIN,    // 3
        ROLE_MANAGER,      // 4
        SYSTEM,            // 5
        TOKEN,             // 6
        TOKEN_USER,        // 7
        TOKEN_USER_MANAGER // 8
    }

    /* ======== TYPE DECLARATIONS ======== */

    struct TokenInfo {
        address tokenAddress;
        uint16 customGroupId;
        uint16[16] groupIds; // groupIds[0] = size, groupIds[1..size] = actual group IDs, max 15 IDs
        address implementationAddress;
    }

    /* ======== SygFactory Storage ======== */

    address public getSygTokenImplementation;
    mapping(address tokenAddress => TokenInfo info) internal tokenInfoMap;
    uint16 internal nextCustomGroupId;
    address public getSygTokenDestroyedImplementation;
}
