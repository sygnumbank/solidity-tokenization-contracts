# solidity-tokenization-contracts

Sygnum tokenization smart contracts, maintained by the [Sygnum](https://www.sygnum.com) Blockchain team
(blockchain@sygnum.com).

| Folder | Contract |
| --- | --- |
| [`SygFactory`](./SygFactory) | Upgradeable factory that deploys SygToken proxies and manages their roles and permissions |
| [`SygToken`](./SygToken) | Upgradeable, pausable ERC20 with role-based permissions, a Chainlink data feed and fund recovery |
| [`SygTokenDestroyed`](./SygTokenDestroyed) | Implementation for destroyed tokens: not upgradeable, only allows fund recovery |

The repository is one Foundry project. [`libs`](./libs) holds the shared libraries the contracts import. Run from
the repository root:

```sh
forge soldeer install
forge build
forge test                              # every contract
forge test --match-path 'SygToken/**'   # one folder
```

## Mainnet deployments

Same addresses on Ethereum (1), Polygon (137) and zkSync Era (324):

| Contract | Address | Explorers |
| --- | --- | --- |
| SygFactory (`UUPSProxy`, the entry point) | `0x7427f3e0e32eb1ee19516aa5c6abc99267a3ec89` | [Etherscan](https://etherscan.io/address/0x7427f3e0e32eb1ee19516aa5c6abc99267a3ec89) · [Polygonscan](https://polygonscan.com/address/0x7427f3e0e32eb1ee19516aa5c6abc99267a3ec89) · [zkSync Explorer](https://explorer.zksync.io/address/0x7427f3e0e32eb1ee19516aa5c6abc99267a3ec89) |
| SygFactory implementation | `0x11b2af61c6433e898f8a24138fc58318ce543aff` | [Etherscan](https://etherscan.io/address/0x11b2af61c6433e898f8a24138fc58318ce543aff) · [Polygonscan](https://polygonscan.com/address/0x11b2af61c6433e898f8a24138fc58318ce543aff) · [zkSync Explorer](https://explorer.zksync.io/address/0x11b2af61c6433e898f8a24138fc58318ce543aff) |
| SygToken implementation | `0x7030fe438be6ed196b8886616bbf5a245c267339` | [Etherscan](https://etherscan.io/address/0x7030fe438be6ed196b8886616bbf5a245c267339) · [Polygonscan](https://polygonscan.com/address/0x7030fe438be6ed196b8886616bbf5a245c267339) · [zkSync Explorer](https://explorer.zksync.io/address/0x7030fe438be6ed196b8886616bbf5a245c267339) |
| SygTokenDestroyed implementation | `0x0e4bbe4ac7e8cfd32c2b36deab9637d08b765a60` | [Etherscan](https://etherscan.io/address/0x0e4bbe4ac7e8cfd32c2b36deab9637d08b765a60) · [Polygonscan](https://polygonscan.com/address/0x0e4bbe4ac7e8cfd32c2b36deab9637d08b765a60) · [zkSync Explorer](https://explorer.zksync.io/address/0x0e4bbe4ac7e8cfd32c2b36deab9637d08b765a60) |

To check that these contracts run the code in this repository, run with [Foundry](https://getfoundry.sh) and `jq` installed:

```sh
./verify-deployments.sh <rpc-url>
```

It builds the repository, compares each contract's compiled runtime bytecode with the bytecode at its address on the RPC URL's chain, and checks that the proxy and the factory point at the implementations above. The metadata hash solc appends to the bytecode is ignored: it covers each source file's exact text and path, and the paths differ from the build that was deployed. The check proves the same executable code, not the same comments or whitespace.

## Security

Report vulnerabilities to security@sygnum.com, never in public issues. See [SECURITY.md](./SECURITY.md).

## Contributing

See [CONTRIBUTING.md](./CONTRIBUTING.md).

## License

Apache-2.0 with Commons Clause, see [LICENSE](./LICENSE).
