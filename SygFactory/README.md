# SygFactory

Deploys and manages `SygToken` instances and acts as their permission manager. `SygFactory` is itself upgradeable: it sits behind a `UUPSProxy` and its upgrades go through a timelock.

## Contracts

- `contracts/SygFactory.sol`: the entry point; its initializer grants the first PLATFORM_ADMIN and ROLE_MANAGER, maps every SygFactory and SygToken function to its roles, and resolves which permission groups apply to a call
- `contracts/TokenManager.sol`: token deployment, group ids, upgrades, destruction and the token registry (`getTokenInfo`)
- `contracts/RolesManager.sol`: role checks and role updates per group
- `contracts/storage/`: versioned storage layout; `StorageLayoutV1` is frozen, new state goes into a new version
- `interfaces/ISygFactory.sol`: the functions `SygToken` calls on its factory

## Permission groups

- Group 0 belongs to `SygFactory`: its roles apply to direct calls on `SygFactory`
- Each token gets up to 15 manual group ids (1 to 1000) at deployment, changed later with `updateTokenGroupIds`; calls on the token are checked against the roles in those groups
- `enableCustomGroupId` gives a token its own group (from 1001 up), where role updates made through the token are written

## Lifecycle

1. Deploy the `SygToken` and `SygTokenDestroyed` implementations, then `SygFactory` behind a `UUPSProxy`, initialized with both implementations, the platform admin, the role manager and the timelock delay
2. An operator calls `deployToken(name, symbol, decimals, tokenURI, groupIds, timelockDelaySeconds)`: it deploys a token proxy, registers it and grants it the TOKEN role in group 0
3. To upgrade a token, the platform admin sets the new implementation with `updateSygTokenImplementation`, then calls `upgradeToken(token, data)`; once the token's timelock delay has passed, anyone can finish it with `executeTokenUpgrade(token)`, and the admin can stop it with `cancelTokenUpgrade(token)`
4. `destroyToken(token)` upgrades a token to `SygTokenDestroyed` through the same flow

## Roles

| Function | Roles |
|---|---|
| `upgradeToAndCall`, `cancelUpgrade`, `updateSygTokenImplementation`, `upgradeToken`, `cancelTokenUpgrade`, `destroyToken`, `updatePlatformAdmin`, `updateRoleManager`, `updatePauser` | PLATFORM_ADMIN |
| `updateOperator`, `updateSystem`, `updateMinterBurner`, `updateTokenUserManager`, `enableCustomGroupId`, `updateTokenGroupIds` | ROLE_MANAGER |
| `deployToken` | OPERATOR |
| `updateTokenUser`, `blacklistTokenUser` | OPERATOR, SYSTEM |
| `executeUpgrade`, `executeTokenUpgrade` | anyone |

Tokens (TOKEN role) also call `updateTokenUser`, `blacklistTokenUser`, `updateMinterBurner` and `updateTokenUserManager`, always on their own custom group.

## Build and test

```sh
forge soldeer install
forge build
forge test
```

When this folder is part of a repository with other contracts, run these commands from the repository root and select this contract's tests with `forge test --match-path 'SygFactory/**'`.
