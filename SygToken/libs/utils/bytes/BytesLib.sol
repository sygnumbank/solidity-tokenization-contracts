// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title BytesLib
 * @author Sygnum
 * @notice Library for efficient bytes manipulation operations.
 * @dev Provides utility functions for working with bytes arrays.
 */
library BytesLib {
    /**
     * @notice Slices a bytes array from start to end position.
     * @dev Sanitizes input by clamping end to buffer length and start to end.
     *      Uses mcopy for efficient memory copying.
     * @param _data The bytes array to slice.
     * @param _start The starting position (inclusive).
     * @param _end The ending position (exclusive).
     * @return _result The sliced bytes array.
     */
    function slice(
        bytes memory _data,
        uint256 _start,
        uint256 _end
    ) internal pure returns (bytes memory _result) {
        // Sanitize inputs
        _end = _min(_end, _data.length);
        _start = _min(_start, _end);

        // Allocate and copy
        _result = new bytes(_end - _start);
        // solhint-disable-next-line no-inline-assembly
        assembly ("memory-safe") {
            mcopy(add(_result, 0x20), add(add(_data, 0x20), _start), sub(_end, _start))
        }
    }

    /**
     * @notice Returns the minimum of two numbers.
     * @dev Internal helper function for sanitizing slice bounds.
     * @param _a First number.
     * @param _b Second number.
     * @return The smaller of the two numbers.
     */
    function _min(uint256 _a, uint256 _b) private pure returns (uint256) {
        return _a < _b ? _a : _b;
    }
}
