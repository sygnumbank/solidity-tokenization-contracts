// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {Uint8ArrayUtils} from "libs/utils/array/Uint8ArrayUtils.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title Uint8ArrayUtilsTest
 * @notice Comprehensive test suite for Uint8ArrayUtils contract
 * @dev Tests all 10 overloaded _uint8Array functions with 100% coverage
 */
contract Uint8ArrayUtilsTest is Test, Uint8ArrayUtils {

    /* ======== TESTS FOR SINGLE VALUE ======== */

    function test_Uint8Array_SingleValue() public pure {
        uint8[] memory result = _uint8Array(42);

        assertEq(result.length, 1, "Array length should be 1");
        assertEq(result[0], 42, "First value should be 42");
    }

    function test_Uint8Array_SingleValue_Zero() public pure {
        uint8[] memory result = _uint8Array(0);

        assertEq(result.length, 1, "Array length should be 1");
        assertEq(result[0], 0, "First value should be 0");
    }

    function test_Uint8Array_SingleValue_Max() public pure {
        uint8[] memory result = _uint8Array(255);

        assertEq(result.length, 1, "Array length should be 1");
        assertEq(result[0], 255, "First value should be 255");
    }

    /* ======== TESTS FOR TWO VALUES ======== */

    function test_Uint8Array_TwoValues() public pure {
        uint8[] memory result = _uint8Array(1, 2);

        assertEq(result.length, 2, "Array length should be 2");
        assertEq(result[0], 1, "First value should be 1");
        assertEq(result[1], 2, "Second value should be 2");
    }

    function test_Uint8Array_TwoValues_BoundaryValues() public pure {
        uint8[] memory result = _uint8Array(0, 255);

        assertEq(result.length, 2, "Array length should be 2");
        assertEq(result[0], 0, "First value should be 0");
        assertEq(result[1], 255, "Second value should be 255");
    }

    /* ======== TESTS FOR THREE VALUES ======== */

    function test_Uint8Array_ThreeValues() public pure {
        uint8[] memory result = _uint8Array(1, 2, 3);

        assertEq(result.length, 3, "Array length should be 3");
        assertEq(result[0], 1, "First value should be 1");
        assertEq(result[1], 2, "Second value should be 2");
        assertEq(result[2], 3, "Third value should be 3");
    }

    function test_Uint8Array_ThreeValues_MixedValues() public pure {
        uint8[] memory result = _uint8Array(10, 20, 30);

        assertEq(result.length, 3, "Array length should be 3");
        assertEq(result[0], 10, "First value should be 10");
        assertEq(result[1], 20, "Second value should be 20");
        assertEq(result[2], 30, "Third value should be 30");
    }

    /* ======== TESTS FOR FOUR VALUES ======== */

    function test_Uint8Array_FourValues() public pure {
        uint8[] memory result = _uint8Array(1, 2, 3, 4);

        assertEq(result.length, 4, "Array length should be 4");
        assertEq(result[0], 1, "First value should be 1");
        assertEq(result[1], 2, "Second value should be 2");
        assertEq(result[2], 3, "Third value should be 3");
        assertEq(result[3], 4, "Fourth value should be 4");
    }

    function test_Uint8Array_FourValues_LargeNumbers() public pure {
        uint8[] memory result = _uint8Array(100, 150, 200, 250);

        assertEq(result.length, 4, "Array length should be 4");
        assertEq(result[0], 100, "First value should be 100");
        assertEq(result[1], 150, "Second value should be 150");
        assertEq(result[2], 200, "Third value should be 200");
        assertEq(result[3], 250, "Fourth value should be 250");
    }

    /* ======== TESTS FOR FIVE VALUES ======== */

    function test_Uint8Array_FiveValues() public pure {
        uint8[] memory result = _uint8Array(1, 2, 3, 4, 5);

        assertEq(result.length, 5, "Array length should be 5");
        assertEq(result[0], 1, "First value should be 1");
        assertEq(result[1], 2, "Second value should be 2");
        assertEq(result[2], 3, "Third value should be 3");
        assertEq(result[3], 4, "Fourth value should be 4");
        assertEq(result[4], 5, "Fifth value should be 5");
    }

    function test_Uint8Array_FiveValues_AllSame() public pure {
        uint8[] memory result = _uint8Array(42, 42, 42, 42, 42);

        assertEq(result.length, 5, "Array length should be 5");
        for (uint256 i = 0; i < 5; i++) {
            assertEq(result[i], 42, "All values should be 42");
        }
    }

    /* ======== TESTS FOR SIX VALUES ======== */

    function test_Uint8Array_SixValues() public pure {
        uint8[] memory result = _uint8Array(1, 2, 3, 4, 5, 6);

        assertEq(result.length, 6, "Array length should be 6");
        assertEq(result[0], 1, "First value should be 1");
        assertEq(result[1], 2, "Second value should be 2");
        assertEq(result[2], 3, "Third value should be 3");
        assertEq(result[3], 4, "Fourth value should be 4");
        assertEq(result[4], 5, "Fifth value should be 5");
        assertEq(result[5], 6, "Sixth value should be 6");
    }

    function test_Uint8Array_SixValues_DescendingOrder() public pure {
        uint8[] memory result = _uint8Array(60, 50, 40, 30, 20, 10);

        assertEq(result.length, 6, "Array length should be 6");
        assertEq(result[0], 60, "First value should be 60");
        assertEq(result[1], 50, "Second value should be 50");
        assertEq(result[2], 40, "Third value should be 40");
        assertEq(result[3], 30, "Fourth value should be 30");
        assertEq(result[4], 20, "Fifth value should be 20");
        assertEq(result[5], 10, "Sixth value should be 10");
    }

    /* ======== TESTS FOR SEVEN VALUES ======== */

    function test_Uint8Array_SevenValues() public pure {
        uint8[] memory result = _uint8Array(1, 2, 3, 4, 5, 6, 7);

        assertEq(result.length, 7, "Array length should be 7");
        assertEq(result[0], 1, "First value should be 1");
        assertEq(result[1], 2, "Second value should be 2");
        assertEq(result[2], 3, "Third value should be 3");
        assertEq(result[3], 4, "Fourth value should be 4");
        assertEq(result[4], 5, "Fifth value should be 5");
        assertEq(result[5], 6, "Sixth value should be 6");
        assertEq(result[6], 7, "Seventh value should be 7");
    }

    function test_Uint8Array_SevenValues_PrimeNumbers() public pure {
        uint8[] memory result = _uint8Array(2, 3, 5, 7, 11, 13, 17);

        assertEq(result.length, 7, "Array length should be 7");
        assertEq(result[0], 2, "First value should be 2");
        assertEq(result[1], 3, "Second value should be 3");
        assertEq(result[2], 5, "Third value should be 5");
        assertEq(result[3], 7, "Fourth value should be 7");
        assertEq(result[4], 11, "Fifth value should be 11");
        assertEq(result[5], 13, "Sixth value should be 13");
        assertEq(result[6], 17, "Seventh value should be 17");
    }

    /* ======== TESTS FOR EIGHT VALUES ======== */

    function test_Uint8Array_EightValues() public pure {
        uint8[] memory result = _uint8Array(1, 2, 3, 4, 5, 6, 7, 8);

        assertEq(result.length, 8, "Array length should be 8");
        assertEq(result[0], 1, "First value should be 1");
        assertEq(result[1], 2, "Second value should be 2");
        assertEq(result[2], 3, "Third value should be 3");
        assertEq(result[3], 4, "Fourth value should be 4");
        assertEq(result[4], 5, "Fifth value should be 5");
        assertEq(result[5], 6, "Sixth value should be 6");
        assertEq(result[6], 7, "Seventh value should be 7");
        assertEq(result[7], 8, "Eighth value should be 8");
    }

    function test_Uint8Array_EightValues_PowersOfTwo() public pure {
        uint8[] memory result = _uint8Array(1, 2, 4, 8, 16, 32, 64, 128);

        assertEq(result.length, 8, "Array length should be 8");
        assertEq(result[0], 1, "First value should be 1");
        assertEq(result[1], 2, "Second value should be 2");
        assertEq(result[2], 4, "Third value should be 4");
        assertEq(result[3], 8, "Fourth value should be 8");
        assertEq(result[4], 16, "Fifth value should be 16");
        assertEq(result[5], 32, "Sixth value should be 32");
        assertEq(result[6], 64, "Seventh value should be 64");
        assertEq(result[7], 128, "Eighth value should be 128");
    }

    /* ======== TESTS FOR NINE VALUES ======== */

    function test_Uint8Array_NineValues() public pure {
        uint8[] memory result = _uint8Array(1, 2, 3, 4, 5, 6, 7, 8, 9);

        assertEq(result.length, 9, "Array length should be 9");
        assertEq(result[0], 1, "First value should be 1");
        assertEq(result[1], 2, "Second value should be 2");
        assertEq(result[2], 3, "Third value should be 3");
        assertEq(result[3], 4, "Fourth value should be 4");
        assertEq(result[4], 5, "Fifth value should be 5");
        assertEq(result[5], 6, "Sixth value should be 6");
        assertEq(result[6], 7, "Seventh value should be 7");
        assertEq(result[7], 8, "Eighth value should be 8");
        assertEq(result[8], 9, "Ninth value should be 9");
    }

    function test_Uint8Array_NineValues_AllZeros() public pure {
        uint8[] memory result = _uint8Array(0, 0, 0, 0, 0, 0, 0, 0, 0);

        assertEq(result.length, 9, "Array length should be 9");
        for (uint256 i = 0; i < 9; i++) {
            assertEq(result[i], 0, "All values should be 0");
        }
    }

    /* ======== TESTS FOR TEN VALUES ======== */

    function test_Uint8Array_TenValues() public pure {
        uint8[] memory result = _uint8Array(1, 2, 3, 4, 5, 6, 7, 8, 9, 10);

        assertEq(result.length, 10, "Array length should be 10");
        assertEq(result[0], 1, "First value should be 1");
        assertEq(result[1], 2, "Second value should be 2");
        assertEq(result[2], 3, "Third value should be 3");
        assertEq(result[3], 4, "Fourth value should be 4");
        assertEq(result[4], 5, "Fifth value should be 5");
        assertEq(result[5], 6, "Sixth value should be 6");
        assertEq(result[6], 7, "Seventh value should be 7");
        assertEq(result[7], 8, "Eighth value should be 8");
        assertEq(result[8], 9, "Ninth value should be 9");
        assertEq(result[9], 10, "Tenth value should be 10");
    }

    function test_Uint8Array_TenValues_MultipleOfTen() public pure {
        uint8[] memory result = _uint8Array(10, 20, 30, 40, 50, 60, 70, 80, 90, 100);

        assertEq(result.length, 10, "Array length should be 10");
        assertEq(result[0], 10, "First value should be 10");
        assertEq(result[1], 20, "Second value should be 20");
        assertEq(result[2], 30, "Third value should be 30");
        assertEq(result[3], 40, "Fourth value should be 40");
        assertEq(result[4], 50, "Fifth value should be 50");
        assertEq(result[5], 60, "Sixth value should be 60");
        assertEq(result[6], 70, "Seventh value should be 70");
        assertEq(result[7], 80, "Eighth value should be 80");
        assertEq(result[8], 90, "Ninth value should be 90");
        assertEq(result[9], 100, "Tenth value should be 100");
    }

    function test_Uint8Array_TenValues_MaxValues() public pure {
        uint8[] memory result = _uint8Array(255, 254, 253, 252, 251, 250, 249, 248, 247, 246);

        assertEq(result.length, 10, "Array length should be 10");
        assertEq(result[0], 255, "First value should be 255");
        assertEq(result[1], 254, "Second value should be 254");
        assertEq(result[2], 253, "Third value should be 253");
        assertEq(result[3], 252, "Fourth value should be 252");
        assertEq(result[4], 251, "Fifth value should be 251");
        assertEq(result[5], 250, "Sixth value should be 250");
        assertEq(result[6], 249, "Seventh value should be 249");
        assertEq(result[7], 248, "Eighth value should be 248");
        assertEq(result[8], 247, "Ninth value should be 247");
        assertEq(result[9], 246, "Tenth value should be 246");
    }

    /* ======== ADDITIONAL EDGE CASE TESTS ======== */

    function test_Uint8Array_VerifyMemoryIndependence() public pure {
        uint8[] memory array1 = _uint8Array(1, 2, 3);
        uint8[] memory array2 = _uint8Array(4, 5, 6);

        // Verify that arrays are independent
        assertEq(array1[0], 1, "Array1 first value should be 1");
        assertEq(array2[0], 4, "Array2 first value should be 4");

        // Modify array1
        array1[0] = 99;

        // Verify array2 is unchanged
        assertEq(array1[0], 99, "Array1 first value should be modified to 99");
        assertEq(array2[0], 4, "Array2 first value should remain 4");
    }

    function test_Uint8Array_PureFunction_NoStateChange() public pure {
        // This test verifies that _uint8Array functions are pure
        // and don't rely on or modify contract state
        uint8[] memory result = _uint8Array(1, 2, 3, 4, 5);

        require(result.length == 5, "Pure function should work in pure context");
        require(result[0] == 1, "Pure function should return correct values");
    }

    function testFuzz_Uint8Array_SingleValue(uint8 value) public pure {
        uint8[] memory result = _uint8Array(value);

        assertEq(result.length, 1, "Array length should be 1");
        assertEq(result[0], value, "Value should match input");
    }

    function testFuzz_Uint8Array_TwoValues(uint8 value1, uint8 value2) public pure {
        uint8[] memory result = _uint8Array(value1, value2);

        assertEq(result.length, 2, "Array length should be 2");
        assertEq(result[0], value1, "First value should match input");
        assertEq(result[1], value2, "Second value should match input");
    }

    function testFuzz_Uint8Array_ThreeValues(uint8 value1, uint8 value2, uint8 value3) public pure {
        uint8[] memory result = _uint8Array(value1, value2, value3);

        assertEq(result.length, 3, "Array length should be 3");
        assertEq(result[0], value1, "First value should match input");
        assertEq(result[1], value2, "Second value should match input");
        assertEq(result[2], value3, "Third value should match input");
    }
}
