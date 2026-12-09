// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {IERC20} from "libs/ERC20/interfaces/IERC20.sol";
import {IPausable} from "libs/Pausable/interfaces/IPausable.sol";

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title ISygToken
 * @notice Interface for SygToken contract
 * @dev Extends IERC20 and IPausable and defines all public/external SygToken functions
 */
interface ISygToken is IERC20, IPausable {
    /* ======== INITIALIZATION FUNCTIONS ======== */

    /**
     * @notice Initializes the SygToken contract
     * @param _name The name of the token
     * @param _symbol The symbol of the token
     * @param _decimals The number of decimals for the token
     * @param _tokenURI The URI for token metadata
     * @param _permissionManagerAddress Address of the permission manager contract
     */
    function initialize(
        string memory _name,
        string memory _symbol,
        uint8 _decimals,
        string memory _tokenURI,
        address _permissionManagerAddress
    ) external;

    /* ======== ROLE CHECKING FUNCTIONS (from RolesManager) ======== */

    /**
     * @notice Checks if an account is a role manager
     * @param _account The account address to check
     * @return True if the account is a role manager
     */
    function isRoleManager(address _account) external view returns (bool);

    /**
     * @notice Checks if an account is an operator
     * @param _account The account address to check
     * @return True if the account is an operator
     */
    function isOperator(address _account) external view returns (bool);

    /**
     * @notice Checks if an account is a system account
     * @param _account The account address to check
     * @return True if the account is a system account
     */
    function isSystem(address _account) external view returns (bool);

    /**
     * @notice Checks if an account is a pauser
     * @param _account The account address to check
     * @return True if the account is a pauser
     */
    function isPauser(address _account) external view returns (bool);

    /**
     * @notice Checks if an account is a minter/burner
     * @param _account The account address to check
     * @return True if the account is a minter/burner
     */
    function isMinterBurner(address _account) external view returns (bool);

    /**
     * @notice Checks if an account is a token user manager
     * @param _account The account address to check
     * @return True if the account is a token user manager
     */
    function isTokenUserManager(address _account) external view returns (bool);

    /**
     * @notice Checks if an account is a token user
     * @param _account The account address to check
     * @return True if the account is a token user
     */
    function isTokenUser(address _account) external view returns (bool);

    /* ======== ROLE MANAGEMENT FUNCTIONS (from RolesManager) ======== */

    /**
     * @notice Updates the minter/burner status for a given account by calling SygFactory
     * @param _account The address of the account to update
     * @param _minterBurner True to give minter/burner role, false to remove it
     */
    function updateMinterBurner(address _account, bool _minterBurner) external;

    /**
     * @notice Updates the role manager status for a given account by calling SygFactory
     * @param _account The address of the account to update
     * @param _tokenUserManager True to give token user manager role, false to remove it
     */
    function updateTokenUserManager(address _account, bool _tokenUserManager) external;

    /**
     * @notice Updates the token user status for a given account by calling SygFactory
     * @dev Requires custom group ID to be enabled (customGroupId != 0)
     * @param _account The address of the account to update
     * @param _tokenUser True to give token user role, false to remove it
     */
    function updateTokenUser(address _account, bool _tokenUser) external;

    /**
     * @notice Blacklist a user from the token user role for a given account by calling SygFactory
     * @dev Requires custom group ID to be enabled (customGroupId != 0)
     * @param _account The address of the account to update
     * @param _blacklist True to blacklist the user, false to unblacklist
     */
    function blacklistTokenUser(address _account, bool _blacklist) external;

    /* ======== TOKEN MANAGEMENT FUNCTIONS ======== */

    /**
     * @notice Mints tokens to a specified account
     * @param _to The address to receive the minted tokens
     * @param _amount The amount of tokens to mint (in wei)
     */
    function mint(address _to, uint256 _amount) external;

    /**
     * @notice Burns tokens from a specified address
     * @param _from The address to burn tokens from
     * @param _amount The amount of tokens to burn (in wei)
     */
    function burn(address _from, uint256 _amount) external;

    /* ======== VIEW FUNCTIONS ======== */

    /**
     * @notice Gets the token URI
     * @return The token URI string
     */
    function getTokenURI() external view returns (string memory);

    /**
     * @notice Gets the price feed oracle address
     * @return The oracle address (can be zero)
     */
    function getPriceFeedOracleAddress() external view returns (address);

    /**
     * @notice Gets the latest asset price from an AggregatorV3Interface oracle
     * @dev Only works when the configured oracle is an AggregatorV3Interface (not a bundle feed).
     * @return _price The latest price as int256 (guaranteed positive)
     * @return _updatedAt The timestamp of the last price update
     */
    function getPrice() external view returns (int256 _price, uint256 _updatedAt);

    /**
     * @notice Gets the latest bundle data from an IBundleAggregatorProxy oracle
     * @dev Only works when the configured oracle is an IBundleAggregatorProxy (not a V3 price feed).
     *      The returned bytes are an opaque payload whose schema depends on the specific feed being queried.
     *      The caller is responsible for decoding the payload according to that feed's documentation.
     * @return _bundleData The raw bundle data bytes
     * @return _updatedAt The timestamp of the last bundle update
     */
    function getBundleData() external view returns (bytes memory _bundleData, uint256 _updatedAt);

    /**
     * @notice Gets the price feed decimals
     * @dev For AggregatorV3Interface, returns a single-element array.
     *      For IBundleAggregatorProxy, returns the bundleDecimals() array as-is.
     * @return The decimals array
     */
    function getPriceFeedDecimals() external view returns (uint8[] memory);

    /**
     * @notice Gets the price feed description
     * @dev Calls the oracle contract to get the description
     * @return The price feed description string
     */
    function getPriceFeedDescription() external view returns (string memory);

    /* ======== STATE-CHANGING FUNCTIONS ======== */

    /**
     * @notice Forcefully transfers tokens from any account to a whitelisted receiver
     * @dev Only callable by OPERATOR role. Receiver must be whitelisted (TOKEN_USER).
     * @param _from The sender address
     * @param _to The recipient address (must be TOKEN_USER)
     * @param _amount The amount to transfer
     */
    function forcedTransfer(
        address _from,
        address _to,
        uint256 _amount
    ) external;

    /**
     * @notice Updates the token URI
     * @dev Only callable by OPERATOR role
     * @param _newTokenURI The new token URI
     */
    function updateTokenURI(string memory _newTokenURI) external;

    /**
     * @notice Recovers ERC20 tokens or native currency locked in the contract
     * @dev Only callable by OPERATOR role. Use address(0) for native currency.
     * @param _token The token address (zero for native currency)
     * @param _to The recipient address
     * @param _amountWei The amount to recover in wei
     */
    function recoverFunds(
        address _token,
        address payable _to,
        uint256 _amountWei
    ) external;

    /**
     * @notice Updates the price feed oracle address
     * @dev Only callable by PLATFORM_ADMIN role. Can be set to zero to disable oracle.
     * @param _newPriceFeedOracleAddress The new oracle address (can be zero)
     */
    function updatePricefeedOracleAddress(address _newPriceFeedOracleAddress) external;
}
