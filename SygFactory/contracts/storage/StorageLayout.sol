// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import { StorageLayoutV1 } from "./StorageLayoutV1.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
    * @title StorageLayout
    * @author SYGNUM AG - Blockchain team 3301
    * @notice This contract is used to store the state variables of SygFactory.sol and all its derivatives. The storage is separated from the logic to allow for a more flexible upgradeability pattern, avoiding storage collisions
    * @dev CRITICAL: Do NOT add variables directly to this contract!
    * Always create a new versioned base (StorageLayoutV2, StorageLayoutV3, etc.) that inherits from the previous version.
    *
    * Example upgrade path:
    * 1. Create: abstract contract StorageLayoutV2 is StorageLayoutV1 { newVar; }
    * 2. Update: abstract contract StorageLayout is StorageLayoutV2 {}
*/

abstract contract StorageLayout is StorageLayoutV1 {
    // ⚠️ NEVER ADD VARIABLES HERE! See @dev comment above for upgrade instructions.
}
