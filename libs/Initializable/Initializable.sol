// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {InitializableView} from "libs/Initializable/InitializableView.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title Initializable
 * @notice Standard Initializable implementation that extends InitializableView
 * and exposes the public interface functions.
 * @dev This contract introduces an `initializer` modifier to prevent re-initialization of contracts,
 * ensuring that critical setup logic is executed only once, which is especially important in upgradeable contracts.
 */
abstract contract Initializable is InitializableView {
}
