// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {TimelockView} from "./TimelockView.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title Timelock
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Standard Timelock implementation that extends TimelockView
 * and exposes the basic timelock interface functions.
 * @dev Abstract contract that provides a mechanism to delay the execution of transactions.
 */
abstract contract Timelock is TimelockView {
}
