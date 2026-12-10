// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title IERC1967
 * @dev Interface of ERC1967 events emitted by proxies.
 *
 * These events are emitted when the proxy's implementation, admin, or beacon are changed.
 */
interface IERC1967 {
    /**
     * @dev Emitted when the implementation is upgraded.
     * @param implementation The address of the new implementation.
     */
    event Upgraded(address indexed implementation);
}
