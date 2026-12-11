// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @custom:security-contact blockchain@sygnum.com
 * @title ISygFactory
 * @notice Interface for SygFactory contract
 * @dev Defines all public and external SygFactory functions
 */
interface ISygFactory {
    /* ======== INITIALIZATION FUNCTIONS ======== */

    /**
     * @notice Initializes the SygFactory contract
     * @param _initialImplementation The initial implementation address
     * @param _destroyedImplementation The destroyed implementation address for SygTokenDestroyed
     * @param _platformAdmin The address to be assigned the PLATFORM_ADMIN role
     * @param _roleManager The address to be assigned the ROLE_MANAGER role
     * @param _timelockDelaySeconds The delay in seconds before upgrades can be executed
     */
    function initialize(
        address _initialImplementation,
        address _destroyedImplementation,
        address _platformAdmin,
        address _roleManager,
        uint256 _timelockDelaySeconds
    ) external;

    /* ======== ROLE CHECKING FUNCTIONS (from RolesManager) ======== */

    /**
     * @notice Checks if an account has role manager role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against
     * @return True if the account has role manager role within any of the specified groups
     */
    function isRoleManager(address _account, uint16[] memory _groupIds) external view returns (bool);

    /**
     * @notice Checks if an account has operator role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against
     * @return True if the account has operator role within any of the specified groups
     */
    function isOperator(address _account, uint16[] memory _groupIds) external view returns (bool);

    /**
     * @notice Checks if an account has system role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against
     * @return True if the account has system role within any of the specified groups
     */
    function isSystem(address _account, uint16[] memory _groupIds) external view returns (bool);

    /**
     * @notice Checks if an account has pauser role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against
     * @return True if the account has pauser role within any of the specified groups
     */
    function isPauser(address _account, uint16[] memory _groupIds) external view returns (bool);

    /**
     * @notice Checks if an account has minter/burner role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against
     * @return True if the account has minter/burner role within any of the specified groups
     */
    function isMinterBurner(address _account, uint16[] memory _groupIds) external view returns (bool);

    /**
     * @notice Checks if an account has token user manager role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against
     * @return True if the account has token user manager role within any of the specified groups
     */
    function isTokenUserManager(address _account, uint16[] memory _groupIds) external view returns (bool);

    /**
     * @notice Checks if an account has token role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against
     * @return True if the account has token role within any of the specified groups
     */
    function isToken(address _account, uint16[] memory _groupIds) external view returns (bool);

    /**
     * @notice Checks if an account has token user role within any of the specified groups
     * @param _account The account address to check
     * @param _groupIds The group IDs to check against
     * @return True if the account has token user role within any of the specified groups
     */
    function isTokenUser(address _account, uint16[] memory _groupIds) external view returns (bool);

    /* ======== USER MANAGEMENT FUNCTIONS (from RolesManager) ======== */

    /**
     * @notice Updates role manager role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _roleManager Whether to grant (true) or revoke (false) role manager role
     */
    function updateRoleManager(uint16 _groupId, address _account, bool _roleManager) external;

    /**
     * @notice Updates operator role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _operator Whether to grant (true) or revoke (false) operator role
     */
    function updateOperator(uint16 _groupId, address _account, bool _operator) external;

    /**
     * @notice Updates system role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _system Whether to grant (true) or revoke (false) system role
     */
    function updateSystem(uint16 _groupId, address _account, bool _system) external;

    /**
     * @notice Updates pauser role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _pauser Whether to grant (true) or revoke (false) pauser role
     */
    function updatePauser(uint16 _groupId, address _account, bool _pauser) external;

    /**
     * @notice Updates minter/burner role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _minterBurner Whether to grant (true) or revoke (false) minter/burner role
     */
    function updateMinterBurner(uint16 _groupId, address _account, bool _minterBurner) external;

    /**
     * @notice Updates token user manager role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _tokenUserManager Whether to grant (true) or revoke (false) token user manager role
     */
    function updateTokenUserManager(uint16 _groupId, address _account, bool _tokenUserManager) external;

    /**
     * @notice Updates token user role for an account within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to update
     * @param _tokenUser Whether to grant (true) or revoke (false) token user role
     */
    function updateTokenUser(uint16 _groupId, address _account, bool _tokenUser) external;

    /**
     * @notice Blacklist a user from the token user role within a specific group
     * @param _groupId The group ID for the account
     * @param _account The account address to blacklist / unblacklist
     * @param _blacklistTokenUser Whether to blacklist (true) or revoke the blacklist (false)
     */
    function blacklistTokenUser(uint16 _groupId, address _account, bool _blacklistTokenUser) external;

    /* ======== TOKEN MANAGEMENT FUNCTIONS (from TokenManager) ======== */

    /**
     * @notice Gets the current SygToken implementation address
     * @return implementationAddress The implementation address
     */
    function getSygTokenImplementation() external view returns (address implementationAddress);

    /**
     * @notice Updates the SygToken implementation address
     * @param _newImplementation The new implementation address
     */
    function updateSygTokenImplementation(address _newImplementation) external;

    /**
     * @notice Deploys a new token with specified token configuration and group IDs
     * @param _name The name of the token
     * @param _symbol The symbol of the token
     * @param _decimals The number of decimals for the token
     * @param _tokenURI The URI for token metadata
     * @param _groupIds The manual group IDs for the token (must be in range 0-1000), maximum 15 IDs
     * @return _token The deployed token address
     */
    function deployToken(
        string memory _name,
        string memory _symbol,
        uint8 _decimals,
        string memory _tokenURI,
        uint16[] memory _groupIds
    ) external returns (address _token);

    /**
     * @notice Updates group IDs for a token
     * @param _token The token address
     * @param _groupIds The new group IDs for the token, maximum 15 IDs
     */
    function updateTokenGroupIds(address _token, uint16[] memory _groupIds) external;

    /**
     * @notice Enables a custom group ID for a token
     * @param _token The token address
     */
    function enableCustomGroupId(address _token) external;

    /**
     * @notice Upgrades a token to the latest implementation
     * @param _token The token address to upgrade
     * @param _data The data to call on upgrade
     */
    function upgradeToken(address _token, bytes memory _data) external;

    /**
     * @notice Executes a scheduled token upgrade after the timelock delay
     * @param _token The token address to complete the upgrade for
     */
    function executeTokenUpgrade(address _token) external;

    /**
     * @notice Cancels a scheduled token upgrade
     * @param _token The token address to cancel the upgrade for
     */
    function cancelTokenUpgrade(address _token) external;

    /**
     * @notice Destroys a token by upgrading it to the destroyed implementation
     * @dev For asynchronous upgrades, use executeTokenUpgrade to complete the destruction
     * @param _token The token address to destroy
     */
    function destroyToken(address _token) external;

    /**
     * @notice Gets token information with properly formatted group IDs
     * @param _tokenAddress The address of the token
     * @return tokenAddress The token address
     * @return groupIds Dynamic array containing only the actual group IDs
     * @return implementationAddress The implementation address
     * @return customGroupId The custom group ID (0 if not enabled)
     */
    function getTokenInfo(address _tokenAddress) external view returns (
        address tokenAddress,
        uint16[] memory groupIds,
        address implementationAddress,
        uint16 customGroupId
    );

    /**
     * @notice Gets the destroyed implementation address for SygToken
     * @return The address of the SygTokenDestroyed implementation
     */
    function getSygTokenDestroyedImplementation() external view returns (address);
}
