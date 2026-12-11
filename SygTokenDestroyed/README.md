# SygTokenDestroyed

Terminal implementation for a destroyed `SygToken`. `SygFactory.destroyToken` upgrades a token proxy to it, and from then on the token:

- rejects every call, ERC20 functions included: the fallback reverts with `ContractDestroyed`
- keeps only `recoverFunds(token, to, amount)` to rescue remaining ETH or ERC20 tokens, still gated by `SygFactory`'s permissions (the permission manager address survives the upgrade in its ERC-7201 slot)
- can never be upgraded again: `UUPSNotUpgradeable` exposes `proxiableUUID` but no upgrade function

Balances stay in storage but can no longer be read or moved. No initialization is needed: the state the contract relies on is already set by `SygToken`.

## Contracts

- `contracts/SygTokenDestroyed.sol`: the implementation
- `contracts/interfaces/ISygDestroyedImplementation.sol`: `recoverFunds`, the `ContractDestroyed` error and the `isSygTokenDestroyedImplementation()` marker, which `SygFactory` checks when it is initialized

## Build and test

- In the monorepo: `npm run test -- --appName SygTokenDestroyed`
- In an export: `forge soldeer install`, then `forge test` (in a bundle: `forge test --match-path 'SygTokenDestroyed/**'`)
