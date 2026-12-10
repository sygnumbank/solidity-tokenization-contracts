// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {StorageLayout} from './storage/StorageLayout.sol';
import {Initializable} from "libs/Initializable/Initializable.sol";
import {ERC20SygToken} from "./ERC20SygToken.sol";
import {UUPSTimelockUpgradeable} from "libs/UUPS/UUPSTimelockUpgradeable.sol";
import {ChainlinkDataFeed} from "./ChainlinkDataFeed.sol";
import {ISygFactory} from "apps/tokenization/SygFactory/interfaces/ISygFactory.sol";
import {PausableSygToken} from "./PausableSygToken.sol";
import {FundRecoveryCore} from "libs/FundRecovery/FundRecoveryCore.sol";

/**
 * @title SygToken
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Tokenization contract for creating and managing digital assets with role-based permissions
 * @dev This contract combines ERC20 functionality with permission management for controlled tokenization.
 *      It supports features like minting, burning, and transfer restrictions based on user roles.
 *      Uses UUPSTimelockUpgradeable for secure, delayed upgrades.
 */
 // TODO: Inherit from ISygToken
/**
 * @custom:security-contact blockchain@sygnum.com
 */
contract SygToken is Initializable, ERC20SygToken, UUPSTimelockUpgradeable, ChainlinkDataFeed, PausableSygToken, FundRecoveryCore {
    /* ======== ERRORS ======== */

    error ContractNotInitializedAfterUpgrade();
    error UnauthorizedUpgrade(address caller, address expectedPermissionManager);
    error SameTokenURI(string _tokenURI);

    /* ======== EVENTS ======== */

    event TokenURIUpdated(string previousTokenURI, string newTokenURI);
    event ForcedTransfer(address indexed from, address indexed to, uint256 amount);

    /* ======== INITIALIZER ======== */

    /**
     * @notice Initializes the SygToken contract
     * @param _name The name of the token
     * @param _symbol The symbol of the token
     * @param _decimals The number of decimals for the token
     * @param _tokenURI The URI for the token metadata
     * @param _permissionManagerAddress Address of the permission manager contract
     * @param _timelockDelaySeconds The delay in seconds before upgrades can be executed
     */
    function initialize(
        string memory _name,
        string memory _symbol,
        uint8 _decimals,
        string memory _tokenURI,
        address _permissionManagerAddress,
        uint256 _timelockDelaySeconds
    ) public onlyProxy initializer {
        _erc20_init(_name, _symbol, _decimals);
        _permissioned_init(_permissionManagerAddress);
        _UUPSTimelock_init(_timelockDelaySeconds);
        if (bytes(getTokenURI).length == 0) {
            getTokenURI = _tokenURI;
        }
    }

    /* ======== EXTERNAL/PUBLIC STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Forcefully transfers tokens from any account to a whitelisted receiver
     * @param _from The sender address
     * @param _to The recipient address (must be TOKEN_USER)
     * @param _amount The amount to transfer
     */
    function forcedTransfer(address _from, address _to, uint256 _amount) external onlyTokenUser(_to) requiresAuth whenNotPaused {
        _transfer(_from, _to, _amount);
        emit ForcedTransfer(_from, _to, _amount);
    }

    /**
     * @notice Updates the token URI
     * @param _newTokenURI The new token URI
     */
    function updateTokenURI(string memory _newTokenURI) external requiresAuth whenNotPaused {
        string memory _previousTokenURI = getTokenURI;
        if (keccak256(bytes(_previousTokenURI)) == keccak256(bytes(_newTokenURI))) {
            revert SameTokenURI(_newTokenURI);
        }
        getTokenURI = _newTokenURI;
        emit TokenURIUpdated(_previousTokenURI, _newTokenURI);
    }

    /**
     * @notice Recovers funds from the contract
     * @dev If _token is address(0), recovers native token (ETH), else recovers ERC20 tokens
     * For ERC-20 tokens, the emitted amounts include both the requested amount and the actual amount received,
     * which may differ for fee-on-transfer tokens.
     * @param _token The token address (zero for native)
     * @param _to The recipient address
     * @param _amount The amount to recover (in wei for native ETH, in token's smallest unit for ERC-20)
     */
    function recoverFunds(address _token, address payable _to, uint256 _amount) external requiresAuth whenNotPaused {
        _recoverFunds(_token, _to, _amount);
    }

    /* ======== VIEW FUNCTIONS ======== */

    /**
     * @notice Marker function to identify SygToken implementations
     * @dev This function provides a reliable way to check if a contract is a SygToken implementation
     *      without relying on functions that may revert in certain states (like getPriceFeedDecimals
     *      when oracle is not configured). This is used by SygTokenChecker for safe interface detection.
     * @return True, indicating this is a SygToken implementation
     */
    function isSygTokenImplementation() external pure returns (bool) {
        return true;
    }

    /* ======== UUPS UPGRADE HOOKS ======== */

    /**
     * @notice Authorizes upgrade to a new implementation
     * @dev Only callable by the permission manager (TokenManager/SygFactory)
     */
    function _authorizeUpgrade(
        address,
        bytes memory
    ) internal view virtual override {
        if (msg.sender != getPermissionManagerAddress()) {
            revert UnauthorizedUpgrade(msg.sender, getPermissionManagerAddress());
        }
    }

    /**
     * @notice Hook that is called before an upgrade is executed
     * @dev Resets the initialized state only if upgrade data is provided (indicating re-initialization is needed)
     */
    function _preUpgradeToAndCallUUPS(address, bytes memory _data) internal virtual override {
        if (_data.length > 0) {
            _resetInitialized();
        }
    }

    /**
     * @notice Hook that is called after an upgrade is executed
     * @dev Enforces that initialization must happen after upgrade when data is provided
     */
    function _postUpgradeToAndCallUUPS(
        address,
        bytes memory _data
    ) internal view virtual override {
        if (_data.length > 0 && !isInitialized()) {
            revert ContractNotInitializedAfterUpgrade();
        }
    }
}
