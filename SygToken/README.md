# SygToken

ERC20 implementation behind every Sygnum tokenized asset. Each token is a `UUPSProxy` deployed by `SygFactory`, which is also the token's permission manager: every restricted call on the token is checked against the roles `SygFactory` holds for the token's permission groups.

## Contracts

- `contracts/SygToken.sol`: the implementation; combines the modules below with timelocked UUPS upgrades and fund recovery
- `contracts/ERC20SygToken.sol`: ERC20 with EIP-2612 `permit`, restricted to whitelisted token users, plus `mint` and `burn`
- `contracts/RolesManager.sol`: role views (`isOperator`, `isTokenUser`, ...) and role updates forwarded to `SygFactory`
- `contracts/PausableSygToken.sol`: `pause` and `unpause`
- `contracts/ChainlinkDataFeed.sol`: optional Chainlink oracle (price feed or bundle aggregator) for the asset's price
- `contracts/utils/SygTokenChecker.sol`: library that checks whether an address is a SygToken implementation
- `contracts/storage/`: versioned storage layout; `StorageLayoutV1` is frozen, new state goes into a new version
- `interfaces/ISygToken.sol`: the token's external functions

## Key features

- **Whitelisted token:** transfers, `transferFrom`, `mint`, `burn` and `permit` only involve accounts holding the TOKEN_USER role
- **Forced transfer:** an operator can move tokens from any account to a token user
- **Pausable:** pausing stops transfers, approvals, mint, burn, forced transfers and most administrative calls; views keep working
- **Timelocked upgrades:** only `SygFactory` can upgrade a token, and the upgrade waits for the delay set at deployment
- **Fund recovery:** an operator can recover ETH or ERC20 tokens sent to the token by mistake
- **Destruction:** `SygFactory` can upgrade a token to `SygTokenDestroyed`, after which only fund recovery remains

## Roles

Roles live in `SygFactory`, in the token's groups: the manual group ids chosen at deployment, plus an optional custom group.

| Function | Roles |
|---|---|
| `transfer`, `approve` | TOKEN_USER |
| `transferFrom`, `permit` | anyone (the parties must be token users) |
| `mint`, `burn` | OPERATOR, MINTER_BURNER, SYSTEM |
| `forcedTransfer`, `updateTokenURI`, `recoverFunds` | OPERATOR |
| `updateTokenUser`, `blacklistTokenUser` | OPERATOR, TOKEN_USER_MANAGER |
| `updateMinterBurner`, `updateTokenUserManager` | ROLE_MANAGER |
| `pause`, `unpause` | PAUSER |
| `updatePricefeedOracleAddress` | PLATFORM_ADMIN |

Role updates made through the token are written to its custom group, so they need `enableCustomGroupId` on `SygFactory` first.

## Build and test

```sh
forge soldeer install
forge build
forge test
```

When this folder is part of a repository with other contracts, run these commands from the repository root and select this contract's tests with `forge test --match-path 'SygToken/**'`.
