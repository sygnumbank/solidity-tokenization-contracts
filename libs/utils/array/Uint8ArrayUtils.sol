// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title Uint8ArrayUtils
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Utility functions for creating uint8 arrays
 * @dev Provides helper functions to simplify uint8 array creation in Solidity contracts.
 *      These overloaded functions eliminate the need for manual array creation in application code.
 */
abstract contract Uint8ArrayUtils {
    /* ======== HELPER FUNCTIONS ======== */

    /**
     * @notice Helper function to create a uint8 array from 1 value
     * @param _value1 First value (required)
     * @return Array containing single value
     */
    function _uint8Array(uint8 _value1) internal pure returns (uint8[] memory) {
        uint8[] memory _values = new uint8[](1);
        _values[0] = _value1;
        return _values;
    }

    /**
     * @notice Helper function to create a uint8 array from 2 values
     */
    function _uint8Array(uint8 _value1, uint8 _value2) internal pure returns (uint8[] memory) {
        uint8[] memory _values = new uint8[](2);
        _values[0] = _value1;
        _values[1] = _value2;
        return _values;
    }

    /**
     * @notice Helper function to create a uint8 array from 3 values
     */
    function _uint8Array(uint8 _value1, uint8 _value2, uint8 _value3) internal pure returns (uint8[] memory) {
        uint8[] memory _values = new uint8[](3);
        _values[0] = _value1;
        _values[1] = _value2;
        _values[2] = _value3;
        return _values;
    }

    /**
     * @notice Helper function to create a uint8 array from 4 values
     */
    function _uint8Array(uint8 _value1, uint8 _value2, uint8 _value3, uint8 _value4) internal pure returns (uint8[] memory) {
        uint8[] memory _values = new uint8[](4);
        _values[0] = _value1;
        _values[1] = _value2;
        _values[2] = _value3;
        _values[3] = _value4;
        return _values;
    }

    /**
     * @notice Helper function to create a uint8 array from 5 values
     */
    function _uint8Array(uint8 _value1, uint8 _value2, uint8 _value3, uint8 _value4, uint8 _value5) internal pure returns (uint8[] memory) {
        uint8[] memory _values = new uint8[](5);
        _values[0] = _value1;
        _values[1] = _value2;
        _values[2] = _value3;
        _values[3] = _value4;
        _values[4] = _value5;
        return _values;
    }

    /**
     * @notice Helper function to create a uint8 array from 6 values
     */
    function _uint8Array(uint8 _value1, uint8 _value2, uint8 _value3, uint8 _value4, uint8 _value5, uint8 _value6) internal pure returns (uint8[] memory) {
        uint8[] memory _values = new uint8[](6);
        _values[0] = _value1;
        _values[1] = _value2;
        _values[2] = _value3;
        _values[3] = _value4;
        _values[4] = _value5;
        _values[5] = _value6;
        return _values;
    }

    /**
     * @notice Helper function to create a uint8 array from 7 values
     */
    function _uint8Array(uint8 _value1, uint8 _value2, uint8 _value3, uint8 _value4, uint8 _value5, uint8 _value6, uint8 _value7) internal pure returns (uint8[] memory) {
        uint8[] memory _values = new uint8[](7);
        _values[0] = _value1;
        _values[1] = _value2;
        _values[2] = _value3;
        _values[3] = _value4;
        _values[4] = _value5;
        _values[5] = _value6;
        _values[6] = _value7;
        return _values;
    }

    /**
     * @notice Helper function to create a uint8 array from 8 values
     */
    function _uint8Array(uint8 _value1, uint8 _value2, uint8 _value3, uint8 _value4, uint8 _value5, uint8 _value6, uint8 _value7, uint8 _value8) internal pure returns (uint8[] memory) {
        uint8[] memory _values = new uint8[](8);
        _values[0] = _value1;
        _values[1] = _value2;
        _values[2] = _value3;
        _values[3] = _value4;
        _values[4] = _value5;
        _values[5] = _value6;
        _values[6] = _value7;
        _values[7] = _value8;
        return _values;
    }

    /**
     * @notice Helper function to create a uint8 array from 9 values
     */
    function _uint8Array(uint8 _value1, uint8 _value2, uint8 _value3, uint8 _value4, uint8 _value5, uint8 _value6, uint8 _value7, uint8 _value8, uint8 _value9) internal pure returns (uint8[] memory) {
        uint8[] memory _values = new uint8[](9);
        _values[0] = _value1;
        _values[1] = _value2;
        _values[2] = _value3;
        _values[3] = _value4;
        _values[4] = _value5;
        _values[5] = _value6;
        _values[6] = _value7;
        _values[7] = _value8;
        _values[8] = _value9;
        return _values;
    }

    /**
     * @notice Helper function to create a uint8 array from 10 values
     */
    function _uint8Array(uint8 _value1, uint8 _value2, uint8 _value3, uint8 _value4, uint8 _value5, uint8 _value6, uint8 _value7, uint8 _value8, uint8 _value9, uint8 _value10) internal pure returns (uint8[] memory) {
        uint8[] memory _values = new uint8[](10);
        _values[0] = _value1;
        _values[1] = _value2;
        _values[2] = _value3;
        _values[3] = _value4;
        _values[4] = _value5;
        _values[5] = _value6;
        _values[6] = _value7;
        _values[7] = _value8;
        _values[8] = _value9;
        _values[9] = _value10;
        return _values;
    }
}
