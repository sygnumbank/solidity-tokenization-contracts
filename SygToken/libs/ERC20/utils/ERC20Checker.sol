// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title ERC20Checker
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Utility library to check if a contract address implements the core ERC20 interface (excluding optional extensions)
 * @dev This library first attempts to use ERC165 to check for ERC20 interface support. If ERC165 is properly
 *      implemented, its response is trusted. Only when ERC165 is not implemented does it fall back to
 *      staticcall verification of required ERC20 view functions.
 *      It is not a guarantee of full ERC20 compliance, but reduces the risk of misidentification.
 *
 *      Per EIP-20, the functions `name()`, `symbol()`, and `decimals()` are optional and are NOT checked here.
 *      Only the required ERC20 view functions are enforced in the fallback check.
 *
 *      State-changing functions (`transfer`, `transferFrom`, `approve`) are NOT checked here.
 *      This is because calling these functions with staticcall may cause some token contracts to revert,
 *      as they might include additional checks or logic that behaves differently in a static context.
 *      Additionally, some tokens may return different values or revert when called in a static context,
 *      which could lead to false negatives. For this reason, only view functions are checked for interface presence.
 */
library ERC20Checker {
    bytes4 private constant INTERFACE_ID_ERC165 = 0x01ffc9a7;
    bytes4 private constant INTERFACE_ID_ERC20 = 0x36372b07;
    bytes4 private constant INTERFACE_ID_INVALID = 0xffffffff;

    /**
     * @notice Checks if a contract address implements the core ERC20 interface
     * @dev First attempts ERC165 interface detection. If ERC165 is properly implemented, its response is trusted.
     *      Only when ERC165 is not implemented does it fall back to staticcall verification of required ERC20 view functions.
     *      Optional metadata functions (name, symbol, decimals) are NOT checked per EIP-20.
     *      State-changing functions (transfer, transferFrom, approve) are NOT checked to avoid false negatives due to staticcall behavior.
     * @param _tokenAddress The address to check
     * @return isErc20 True if the address is likely an ERC20 contract, false otherwise
     */
    function isERC20(
        address _tokenAddress
    ) internal view returns (bool isErc20) {
        if (_tokenAddress == address(0)) {
            return false;
        }

        if (_tokenAddress.code.length == 0) {
            return false;
        }
        
        (bool _supportsERC165, bool _validERC165) = _isValidERC165(_tokenAddress);
        if (_supportsERC165) {
            if (!_validERC165) {
                return false;
            }
            if (!_checkERC20ViaERC165(_tokenAddress)) {
                return false;
            }
            return true;
        }

        return _checkERC20Functions(_tokenAddress);
    }

    /**
     * @notice Checks if a contract properly implements ERC165 and returns (supportsERC165, validERC165)
     * @dev Returns (false, false) if staticcall fails or returns malformed data (not ERC165, allow fallback)
     *      Returns (true, false) if claims ERC165 but is invalid (do not fallback)
     *      Returns (true, true) if valid ERC165
     */
    function _isValidERC165(
        address _contractAddress
    ) private view returns (bool _supportsERC165, bool _validERC165) {
        (bool _success1, bytes memory _data1) = _contractAddress.staticcall(
            abi.encodeWithSignature(
                "supportsInterface(bytes4)",
                INTERFACE_ID_ERC165
            )
        );
        if (!_success1 || _data1.length < 32) {
            // Not ERC165, allow fallback
            return (false, false);
        }

        // Validate ERC165 implementation by checking it doesn't support invalid interface
        (bool _success2, bytes memory _data2) = _contractAddress.staticcall(
            abi.encodeWithSignature(
                "supportsInterface(bytes4)",
                INTERFACE_ID_INVALID
            )
        );
        if (!_success2 || _data2.length < 32) {
            // Claims ERC165 but invalid/malformed, treat as invalid, do not fallback
            return (true, false);
        }
        bool _claimsInvalidSupport = abi.decode(_data2, (bool));
        if (_claimsInvalidSupport) {
            // Invalid ERC165 implementation - should never return true for 0xffffffff
            return (true, false);
        }
        // Valid ERC165
        return (true, true);
    }

    /**
     * @notice Checks if a contract supports ERC20 interface via ERC165
     * @dev Only call this function if _isValidERC165 returns true
     * @param _contractAddress The address to check
     * @return supportsERC20 True if the contract supports ERC20 interface, false otherwise
     */
    function _checkERC20ViaERC165(
        address _contractAddress
    ) private view returns (bool supportsERC20) {
        (bool _success, bytes memory _data) = _contractAddress.staticcall(
            abi.encodeWithSignature(
                "supportsInterface(bytes4)",
                INTERFACE_ID_ERC20
            )
        );

        if (!_success || _data.length < 32) {
            return false;
        }

        return abi.decode(_data, (bool));
    }

    /**
     * @notice Checks if a contract implements the core ERC20 interface through staticcall verification
     * @dev Verifies the presence of all required ERC20 view functions
     * @param _tokenAddress The address to check
     * @return hasERC20Functions True if all required ERC20 functions are present, false otherwise
     */
    function _checkERC20Functions(
        address _tokenAddress
    ) private view returns (bool hasERC20Functions) {
        // Check totalSupply()
        (bool _okTotalSupply, bytes memory _totalSupplyData) = _tokenAddress
            .staticcall(abi.encodeWithSignature("totalSupply()"));
        if (!_okTotalSupply || _totalSupplyData.length < 32) return false;

        // Check balanceOf(address)
        (bool _okBalanceOf, bytes memory _balanceOfData) = _tokenAddress
            .staticcall(
                abi.encodeWithSignature("balanceOf(address)", address(0))
            );
        if (!_okBalanceOf || _balanceOfData.length < 32) return false;

        // Check allowance(address,address)
        (bool _okAllowance, bytes memory _allowanceData) = _tokenAddress
            .staticcall(
                abi.encodeWithSignature(
                    "allowance(address,address)",
                    address(0),
                    address(0)
                )
            );
        if (!_okAllowance || _allowanceData.length < 32) return false;

        return true;
    }
}
