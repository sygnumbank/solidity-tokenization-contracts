# solidity-tokenization-contracts

Sygnum tokenization smart contracts, maintained by the [Sygnum](https://www.sygnum.com) Blockchain team
(blockchain@sygnum.com).

| Folder | Contract |
| --- | --- |
| [`SygFactory`](./SygFactory) | Upgradeable factory that deploys SygToken proxies and manages their roles and permissions |
| [`SygToken`](./SygToken) | Upgradeable, pausable ERC20 with role-based permissions, a Chainlink data feed and fund recovery |
| [`SygTokenDestroyed`](./SygTokenDestroyed) | Implementation for destroyed tokens: not upgradeable, only allows fund recovery |

Each folder is a standalone Foundry project:

```sh
cd SygToken
forge soldeer install
forge build
forge test
```

## Security

Report vulnerabilities to security@sygnum.com, never in public issues. See [SECURITY.md](./SECURITY.md).

## Contributing

See [CONTRIBUTING.md](./CONTRIBUTING.md).

## License

Apache-2.0 with Commons Clause, see [LICENSE](./LICENSE).
