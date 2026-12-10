// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import {SygTokenChecker} from "../contracts/utils/SygTokenChecker.sol";
import {IERC1822Proxiable} from "libs/UUPS/interface/IERC1822.sol";
import {UUPSUtils} from "libs/UUPS/UUPSUtils.sol";

contract SygTokenCheckerTest is Test {
    /* ======== TESTS: isSygToken ======== */

    /// @notice Returns false for zero address
    function test_IsSygToken_ReturnsFalseForZeroAddress() public view {
        assertFalse(SygTokenChecker.isSygToken(address(0)));
    }

    /// @notice Returns false for EOA (no code)
    function test_IsSygToken_ReturnsFalseForEOA() public {
        address eoa = makeAddr("eoa");
        assertFalse(SygTokenChecker.isSygToken(eoa));
    }

    /// @notice Returns false for contract without ERC20
    function test_IsSygToken_ReturnsFalseForNonERC20() public {
        MockNonERC20 nonERC20 = new MockNonERC20();
        assertFalse(SygTokenChecker.isSygToken(address(nonERC20)));
    }

    /// @notice Returns false for contract without UUPS
    function test_IsSygToken_ReturnsFalseForNonUUPS() public {
        MockERC20WithoutUUPS erc20 = new MockERC20WithoutUUPS();
        assertFalse(SygTokenChecker.isSygToken(address(erc20)));
    }

    /// @notice Returns false for contract without isRoleManager
    function test_IsSygToken_ReturnsFalseForNoIsRoleManager() public {
        MockERC20UUPSWithoutRoleManager mock = new MockERC20UUPSWithoutRoleManager();
        assertFalse(SygTokenChecker.isSygToken(address(mock)));
    }

    /// @notice Returns false for contract with invalid isRoleManager response
    function test_IsSygToken_ReturnsFalseForInvalidIsRoleManager() public {
        MockERC20UUPSInvalidRoleManager mock = new MockERC20UUPSInvalidRoleManager();
        assertFalse(SygTokenChecker.isSygToken(address(mock)));
    }

    /// @notice Returns true for valid SygToken implementation
    function test_IsSygToken_ReturnsTrueForValidSygToken() public {
        MockValidSygToken sygToken = new MockValidSygToken();
        assertTrue(SygTokenChecker.isSygToken(address(sygToken)));
    }

    /// @notice Returns true for uninitialized SygToken implementation (oracle not configured)
    /// @dev This is critical for validating implementation contracts before they're initialized
    function test_IsSygToken_ReturnsTrueForUninitializedSygToken() public {
        MockUninitializedSygToken sygToken = new MockUninitializedSygToken();
        assertTrue(SygTokenChecker.isSygToken(address(sygToken)));
    }

    /// @notice Returns false for contract without isSygTokenImplementation function (false positive prevention)
    function test_IsSygToken_ReturnsFalseForMissingMarkerFunction() public {
        MockContractWithoutMarker mock = new MockContractWithoutMarker();
        assertFalse(SygTokenChecker.isSygToken(address(mock)));
    }

    /// @notice Returns false for contract with isSygTokenImplementation returning false
    function test_IsSygToken_ReturnsFalseForMarkerReturningFalse() public {
        MockContractWithFalseMarker mock = new MockContractWithFalseMarker();
        assertFalse(SygTokenChecker.isSygToken(address(mock)));
    }

    /// @notice Returns false for contract with isSygTokenImplementation that reverts
    function test_IsSygToken_ReturnsFalseForRevertingMarker() public {
        MockContractWithRevertingMarker mock = new MockContractWithRevertingMarker();
        assertFalse(SygTokenChecker.isSygToken(address(mock)));
    }

    /// @notice Returns false for contract with isSygTokenImplementation returning invalid data length
    function test_IsSygToken_ReturnsFalseForInvalidReturnDataLength() public {
        MockContractWithInvalidReturnLength mock = new MockContractWithInvalidReturnLength();
        assertFalse(SygTokenChecker.isSygToken(address(mock)));
    }
}

/* ======== MOCK CONTRACTS ======== */

/// @notice Mock contract without ERC20 or UUPS
contract MockNonERC20 {
    function someFunction() external pure returns (uint256) {
        return 42;
    }
}

/// @notice Mock contract with ERC20 but no UUPS
contract MockERC20WithoutUUPS {
    function name() external pure returns (string memory) {
        return "Mock";
    }
    function symbol() external pure returns (string memory) {
        return "MCK";
    }
    function decimals() external pure returns (uint8) {
        return 18;
    }
    function totalSupply() external pure returns (uint256) {
        return 1000;
    }
    function balanceOf(address) external pure returns (uint256) {
        return 100;
    }
    function transfer(address, uint256) external pure returns (bool) {
        return true;
    }
    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }
    function approve(address, uint256) external pure returns (bool) {
        return true;
    }
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
}

/// @notice Mock contract with ERC20 and UUPS but no isRoleManager
contract MockERC20UUPSWithoutRoleManager is IERC1822Proxiable {
    function name() external pure returns (string memory) {
        return "Mock";
    }
    function symbol() external pure returns (string memory) {
        return "MCK";
    }
    function decimals() external pure returns (uint8) {
        return 18;
    }
    function totalSupply() external pure returns (uint256) {
        return 1000;
    }
    function balanceOf(address) external pure returns (uint256) {
        return 100;
    }
    function transfer(address, uint256) external pure returns (bool) {
        return true;
    }
    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }
    function approve(address, uint256) external pure returns (bool) {
        return true;
    }
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
    function proxiableUUID() external pure returns (bytes32) {
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }
}

/// @notice Mock contract with ERC20, UUPS, but invalid isRoleManager response
contract MockERC20UUPSInvalidRoleManager is IERC1822Proxiable {
    function name() external pure returns (string memory) {
        return "Mock";
    }
    function symbol() external pure returns (string memory) {
        return "MCK";
    }
    function decimals() external pure returns (uint8) {
        return 18;
    }
    function totalSupply() external pure returns (uint256) {
        return 1000;
    }
    function balanceOf(address) external pure returns (uint256) {
        return 100;
    }
    function transfer(address, uint256) external pure returns (bool) {
        return true;
    }
    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }
    function approve(address, uint256) external pure returns (bool) {
        return true;
    }
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
    function proxiableUUID() external pure returns (bytes32) {
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }
    // Returns data less than 32 bytes by using raw assembly
    function isRoleManager(address) external pure {
        assembly {
            // Return 16 bytes (less than 32)
            let ptr := mload(0x40)
            mstore(ptr, 0x1234567890abcdef)
            return(ptr, 16)
        }
    }
}

/// @notice Mock valid SygToken with all required functions
contract MockValidSygToken is IERC1822Proxiable {
    function name() external pure returns (string memory) {
        return "Mock";
    }
    function symbol() external pure returns (string memory) {
        return "MCK";
    }
    function decimals() external pure returns (uint8) {
        return 18;
    }
    function totalSupply() external pure returns (uint256) {
        return 1000;
    }
    function balanceOf(address) external pure returns (uint256) {
        return 100;
    }
    function transfer(address, uint256) external pure returns (bool) {
        return true;
    }
    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }
    function approve(address, uint256) external pure returns (bool) {
        return true;
    }
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
    function proxiableUUID() external pure returns (bytes32) {
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }
    function isRoleManager(address) external pure returns (bool) {
        return false;
    }
    function isSygTokenImplementation() external pure returns (bool) {
        return true;
    }
}

/// @notice Mock uninitialized SygToken implementation (oracle not configured)
/// @dev This simulates a valid SygToken implementation that passes validation via marker function
contract MockUninitializedSygToken is IERC1822Proxiable {
    function name() external pure returns (string memory) {
        return "Mock";
    }
    function symbol() external pure returns (string memory) {
        return "MCK";
    }
    function decimals() external pure returns (uint8) {
        return 18;
    }
    function totalSupply() external pure returns (uint256) {
        return 1000;
    }
    function balanceOf(address) external pure returns (uint256) {
        return 100;
    }
    function transfer(address, uint256) external pure returns (bool) {
        return true;
    }
    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }
    function approve(address, uint256) external pure returns (bool) {
        return true;
    }
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
    function proxiableUUID() external pure returns (bytes32) {
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }
    function isRoleManager(address) external pure returns (bool) {
        return false;
    }
    function isSygTokenImplementation() external pure returns (bool) {
        return true;
    }
}

/// @notice Mock contract without isSygTokenImplementation function (false positive test)
/// @dev Has all ERC20, UUPS, and isRoleManager but missing the marker function
contract MockContractWithoutMarker is IERC1822Proxiable {
    function name() external pure returns (string memory) {
        return "Mock";
    }
    function symbol() external pure returns (string memory) {
        return "MCK";
    }
    function decimals() external pure returns (uint8) {
        return 18;
    }
    function totalSupply() external pure returns (uint256) {
        return 1000;
    }
    function balanceOf(address) external pure returns (uint256) {
        return 100;
    }
    function transfer(address, uint256) external pure returns (bool) {
        return true;
    }
    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }
    function approve(address, uint256) external pure returns (bool) {
        return true;
    }
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
    function proxiableUUID() external pure returns (bytes32) {
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }
    function isRoleManager(address) external pure returns (bool) {
        return false;
    }
    // No isSygTokenImplementation() function
}

/// @notice Mock contract with isSygTokenImplementation returning false
contract MockContractWithFalseMarker is IERC1822Proxiable {
    function name() external pure returns (string memory) {
        return "Mock";
    }
    function symbol() external pure returns (string memory) {
        return "MCK";
    }
    function decimals() external pure returns (uint8) {
        return 18;
    }
    function totalSupply() external pure returns (uint256) {
        return 1000;
    }
    function balanceOf(address) external pure returns (uint256) {
        return 100;
    }
    function transfer(address, uint256) external pure returns (bool) {
        return true;
    }
    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }
    function approve(address, uint256) external pure returns (bool) {
        return true;
    }
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
    function proxiableUUID() external pure returns (bytes32) {
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }
    function isRoleManager(address) external pure returns (bool) {
        return false;
    }
    function isSygTokenImplementation() external pure returns (bool) {
        return false; // Returns false to indicate not a valid SygToken
    }
}

/// @notice Mock contract with isSygTokenImplementation that reverts
contract MockContractWithRevertingMarker is IERC1822Proxiable {
    function name() external pure returns (string memory) {
        return "Mock";
    }
    function symbol() external pure returns (string memory) {
        return "MCK";
    }
    function decimals() external pure returns (uint8) {
        return 18;
    }
    function totalSupply() external pure returns (uint256) {
        return 1000;
    }
    function balanceOf(address) external pure returns (uint256) {
        return 100;
    }
    function transfer(address, uint256) external pure returns (bool) {
        return true;
    }
    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }
    function approve(address, uint256) external pure returns (bool) {
        return true;
    }
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
    function proxiableUUID() external pure returns (bytes32) {
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }
    function isRoleManager(address) external pure returns (bool) {
        return false;
    }
    function isSygTokenImplementation() external pure {
        revert("Not implemented");
    }
}

/// @notice Mock contract with isSygTokenImplementation returning invalid data length
contract MockContractWithInvalidReturnLength is IERC1822Proxiable {
    function name() external pure returns (string memory) {
        return "Mock";
    }
    function symbol() external pure returns (string memory) {
        return "MCK";
    }
    function decimals() external pure returns (uint8) {
        return 18;
    }
    function totalSupply() external pure returns (uint256) {
        return 1000;
    }
    function balanceOf(address) external pure returns (uint256) {
        return 100;
    }
    function transfer(address, uint256) external pure returns (bool) {
        return true;
    }
    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }
    function approve(address, uint256) external pure returns (bool) {
        return true;
    }
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
    function proxiableUUID() external pure returns (bytes32) {
        return UUPSUtils.IMPLEMENTATION_SLOT;
    }
    function isRoleManager(address) external pure returns (bool) {
        return false;
    }
    function isSygTokenImplementation() external pure {
        assembly {
            // Return 16 bytes instead of 32 (invalid ABI encoding for bool)
            let ptr := mload(0x40)
            mstore(ptr, 0x01)
            return(ptr, 16)
        }
    }
}
