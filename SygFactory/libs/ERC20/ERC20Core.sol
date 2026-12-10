// SPDX-License-Identifier: AGPL-3.0-only
pragma solidity >=0.8.0;

/*//////////////////////////////////////////////////////////////
                            CUSTOM ERRORS
//////////////////////////////////////////////////////////////*/

error PermitDeadlineExpired();
error InvalidSigner();
error ZeroAddress();

/**
 * @title ERC20Core
 * @author SYGNUM AG - Blockchain team 3301
 * @notice Core ERC20 implementation with slot storage pattern
 * @dev This contract is a copy of the ERC20 contract from Solmate with a few twist:
 *   1. The variables use slot storage pattern for better encapsulation
 *   2. The contract has been made upgradeable
 *   3. Require statements have been replaced with custom errors
 */

/** Solmate notes: */
/// @notice Modern and gas efficient ERC20 + EIP-2612 implementation.
/// @author Solmate (https://github.com/transmissions11/solmate/blob/main/src/tokens/ERC20.sol)
/// @author Modified from Uniswap (https://github.com/Uniswap/uniswap-v2-core/blob/master/contracts/UniswapV2ERC20.sol)
/// @dev Do not manually set balances without updating totalSupply, as the sum of all user balances must not exceed it.
/**
 * @custom:security-contact blockchain@sygnum.com
 */
abstract contract ERC20Core {
    /* ======== STATE VARIABLES ======== */
    
    /**
     * @dev ERC20_STORAGE_SLOT is a constant used to locate the ERC20Storage struct in storage.
     * This ensures a unique storage slot, minimizing collision risks with other storage variables in the contract.
     * It's calculated as keccak256(abi.encode(uint256(keccak256("ERC20Core.ERC20Storage")) - 1)) & ~bytes32(uint256(0xff)).
     */
    bytes32 private constant ERC20_CORE_STORAGE_SLOT =
        0x67df8e602072ae967fe4567cec1273e29da0bd7a5a1af20d9b5c8d3f0d838500;

    /// @custom:storage-location erc7201:ERC20Core.ERC20Storage
    struct ERC20Storage {
        // METADATA STORAGE
        string name;
        string symbol;
        uint8 decimals;
        // ERC20 STORAGE
        uint256 totalSupply;
        mapping(address account => uint256 balance) balanceOf;
        mapping(address owner => mapping(address spender => uint256 amount)) allowance;
        // EIP-2612 STORAGE
        uint256 INITIAL_CHAIN_ID;
        bytes32 INITIAL_DOMAIN_SEPARATOR;
        mapping(address account => uint256 nonce) nonces;
    }
    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/

    event Transfer(address indexed from, address indexed to, uint256 amount);

    event Approval(
        address indexed owner,
        address indexed spender,
        uint256 amount
    );

    /*//////////////////////////////////////////////////////////////
                            VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns the name of the token
     * @return The name of the token
     */
    function _name() internal view returns (string memory) {
        ERC20Storage storage $ = _getERC20Storage();
        return $.name;
    }

    /**
     * @notice Returns the symbol of the token
     * @return The symbol of the token
     */
    function _symbol() internal view returns (string memory) {
        ERC20Storage storage $ = _getERC20Storage();
        return $.symbol;
    }

    /**
     * @notice Returns the decimals of the token
     * @return The decimals of the token
     */
    function _decimals() internal view returns (uint8) {
        ERC20Storage storage $ = _getERC20Storage();
        return $.decimals;
    }

    /**
     * @notice Returns the total supply of the token
     * @return The total supply of the token
     */
    function _totalSupply() internal view returns (uint256) {
        ERC20Storage storage $ = _getERC20Storage();
        return $.totalSupply;
    }

    /**
     * @notice Returns the balance of the specified address
     * @param _account The address to query the balance of
     * @return The balance of the specified address
     */
    function _balanceOf(address _account) internal view returns (uint256) {
        ERC20Storage storage $ = _getERC20Storage();
        return $.balanceOf[_account];
    }

    /**
     * @notice Returns the allowance of the spender for the owner
     * @param _owner The address of the token owner
     * @param _spender The address of the spender
     * @return The allowance amount
     */
    function _allowance(address _owner, address _spender) internal view returns (uint256) {
        ERC20Storage storage $ = _getERC20Storage();
        return $.allowance[_owner][_spender];
    }

    /**
     * @notice Returns the nonce for the specified address (EIP-2612)
     * @param _account The address to query the nonce of
     * @return The nonce of the specified address
     */
    function _nonces(address _account) internal view returns (uint256) {
        ERC20Storage storage $ = _getERC20Storage();
        return $.nonces[_account];
    }

    /*//////////////////////////////////////////////////////////////
                               INITIALIZER
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Initializes the ERC20 token with name, symbol and decimals
     * @dev Idempotent: Only initializes if INITIAL_CHAIN_ID is not already set (default value is 0).
     *      This preserves existing state during upgrades - new init data will not override existing values.
     * @param _tokenName The name of the token
     * @param _tokenSymbol The symbol of the token
     * @param _tokenDecimals The number of decimals for the token
     */
    function _erc20_init(
        string memory _tokenName,
        string memory _tokenSymbol,
        uint8 _tokenDecimals
    ) internal {
        ERC20Storage storage $ = _getERC20Storage();
        if ($.INITIAL_CHAIN_ID == 0) {
            $.name = _tokenName;
            $.symbol = _tokenSymbol;
            $.decimals = _tokenDecimals;

            $.INITIAL_CHAIN_ID = block.chainid;
            $.INITIAL_DOMAIN_SEPARATOR = _computeDomainSeparator();
        }
    }

    /*//////////////////////////////////////////////////////////////
                               ERC20 LOGIC
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Internal function to approve spending allowance
     * @param _owner The address of the token owner
     * @param _spender The address to approve for spending
     * @param _amount The amount to approve
     * @return True if approval was successful
     */
    function _approve(address _owner, address _spender, uint256 _amount) internal returns (bool) {
        if (_owner == address(0) || _spender == address(0)) revert ZeroAddress();

        ERC20Storage storage $ = _getERC20Storage();
        $.allowance[_owner][_spender] = _amount;

        emit Approval(_owner, _spender, _amount);

        return true;
    }

    /**
     * @notice Internal function to transfer tokens between addresses
     * @param _from The address to transfer from
     * @param _to The address to transfer to
     * @param _amount The amount to transfer
     * @return True if transfer was successful
     */
    function _transfer(address _from, address _to, uint256 _amount) internal returns (bool) {
        if (_from == address(0) || _to == address(0)) revert ZeroAddress();

        ERC20Storage storage $ = _getERC20Storage();
        $.balanceOf[_from] -= _amount;

        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            $.balanceOf[_to] += _amount;
        }

        emit Transfer(_from, _to, _amount);

        return true;
    }

    /**
     * @notice Internal function to transfer tokens from one address to another using allowance
     * @param _from The address to transfer from
     * @param _to The address to transfer to
     * @param _amount The amount to transfer
     * @return True if transfer was successful
     */
    function _transferFrom(
        address _from,
        address _to,
        uint256 _amount
    ) internal returns (bool) {
        ERC20Storage storage $ = _getERC20Storage();
        uint256 _allowed = $.allowance[_from][msg.sender]; // Saves gas for limited approvals.

        if (_allowed != type(uint256).max) $.allowance[_from][msg.sender] = _allowed - _amount;

        return _transfer(_from, _to, _amount);
    }

    /*//////////////////////////////////////////////////////////////
                             EIP-2612 LOGIC
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Internal function to handle permit signatures for gasless approvals
     * @param _owner The address of the token owner
     * @param _spender The address to approve for spending
     * @param _value The amount to approve
     * @param _deadline The deadline for the permit
     * @param _v The recovery id of the signature
     * @param _r The r component of the signature
     * @param _s The s component of the signature
     */
    function _permit(
        address _owner,
        address _spender,
        uint256 _value,
        uint256 _deadline,
        uint8 _v,
        bytes32 _r,
        bytes32 _s
    ) internal {
        // solhint-disable-next-line not-rely-on-time
        if (_deadline < block.timestamp) revert PermitDeadlineExpired();

        ERC20Storage storage $ = _getERC20Storage();

        // Unchecked because the only math done is incrementing
        // the owner's nonce which cannot realistically overflow.
        unchecked {
            uint256 _currentNonce = $.nonces[_owner];
            $.nonces[_owner] = _currentNonce + 1;
            
            address _recoveredAddress = ecrecover(
                keccak256(
                    abi.encodePacked(
                        "\x19\x01",
                        _DOMAIN_SEPARATOR(),
                        keccak256(
                            abi.encode(
                                keccak256(
                                    "Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"
                                ),
                                _owner,
                                _spender,
                                _value,
                                _currentNonce,
                                _deadline
                            )
                        )
                    )
                ),
                _v,
                _r,
                _s
            );

            if (_recoveredAddress == address(0) || _recoveredAddress != _owner) revert InvalidSigner();

            $.allowance[_owner][_spender] = _value;
        }

        emit Approval(_owner, _spender, _value);
    }

    /**
     * @notice Returns the domain separator for EIP-712 signatures
     * @return The domain separator hash
     */
    function _DOMAIN_SEPARATOR() internal view returns (bytes32) {
        ERC20Storage storage $ = _getERC20Storage();
        return
            block.chainid == $.INITIAL_CHAIN_ID
                ? $.INITIAL_DOMAIN_SEPARATOR
                : _computeDomainSeparator();
    }

    /**
     * @notice Computes the domain separator for EIP-712 signatures
     * @return The computed domain separator hash
     */
    function _computeDomainSeparator() internal view returns (bytes32) {
        ERC20Storage storage $ = _getERC20Storage();
        return
            keccak256(
                abi.encode(
                    keccak256(
                        "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
                    ),
                    keccak256(bytes($.name)),
                    keccak256("1"),
                    block.chainid,
                    address(this)
                )
            );
    }

    /*//////////////////////////////////////////////////////////////
                        INTERNAL MINT/BURN LOGIC
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Internal function to mint tokens to an address
     * @param _to The address to mint tokens to
     * @param _amount The amount of tokens to mint
     */
    function _mint(address _to, uint256 _amount) internal {
        ERC20Storage storage $ = _getERC20Storage();
        $.totalSupply += _amount;

        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            $.balanceOf[_to] += _amount;
        }

        emit Transfer(address(0), _to, _amount);
    }

    /**
     * @notice Internal function to burn tokens from an address
     * @param _from The address to burn tokens from
     * @param _amount The amount of tokens to burn
     */
    function _burn(address _from, uint256 _amount) internal {
        ERC20Storage storage $ = _getERC20Storage();
        $.balanceOf[_from] -= _amount;

        // Cannot underflow because a user's balance
        // will never be larger than the total supply.
        unchecked {
            $.totalSupply -= _amount;
        }

        emit Transfer(_from, address(0), _amount);
    }

    /* ======== PRIVATE VIEW/PURE FUNCTIONS ======== */

    /**
     * @notice Retrieves the ERC20Storage struct from the storage slot
     * @return $ The ERC20Storage struct reference
     */
    function _getERC20Storage()
        private
        pure
        returns (ERC20Storage storage $)
    {
        // Use assembly to simply slot the storage location into a variable
        // solhint-disable-next-line no-inline-assembly
        assembly {
            $.slot := ERC20_CORE_STORAGE_SLOT
        }
    }
}
