{{
  "language": "Solidity",
  "sources": {
    "contracts/fuses/ZeroBalanceFuse.sol": {
      "content": "// SPDX-License-Identifier: BUSL-1.1\npragma solidity 0.8.26;\n\nimport {IMarketBalanceFuse} from \"./IMarketBalanceFuse.sol\";\n\n/**\n * @title ZeroBalanceFuse\n * @dev A smart contract that implements the IMarketBalanceFuse interface.\n *      The returned zero balance indicates that it is ignored in balance calculations for the associated market.\n */\ncontract ZeroBalanceFuse is IMarketBalanceFuse {\n    uint256 public immutable MARKET_ID;\n\n    constructor(uint256 marketId_) {\n        MARKET_ID = marketId_;\n    }\n\n    /**\n     * @notice Returns the balance of the associated plasma vault in USD.\n     * @dev This implementation always returns 0, as the balance is ignored for this specific market fuse.\n     * @return uint256 Always returns 0, represented in 18 decimals.\n     */\n    function balanceOf() external view override returns (uint256) {\n        return 0;\n    }\n}\n"
    },
    "contracts/fuses/IMarketBalanceFuse.sol": {
      "content": "// SPDX-License-Identifier: BUSL-1.1\npragma solidity 0.8.26;\n\n/// @title Interface for Fuses responsible for providing the balance of the PlasmaVault address in the market in USD\ninterface IMarketBalanceFuse {\n    /// @notice Get the balance of the Plasma Vault in the market in USD\n    /// @dev Notice! Every Balance Fuse have to implement this exact function signature, because it is used by Plasma Vault engine\n    /// @return balanceValue The balance of the Plasma Vault in the market in USD, represented in 18 decimals\n    function balanceOf() external returns (uint256 balanceValue);\n}\n"
    }
  },
  "settings": {
    "remappings": [
      "@openzeppelin/=node_modules/@openzeppelin/",
      "@uniswap/v3-core/=node_modules/@uniswap/v3-core/",
      "eth-gas-reporter/=node_modules/eth-gas-reporter/",
      "ds-test/=lib/forge-std/lib/ds-test/src/",
      "forge-std/=lib/forge-std/src/",
      "foundry-random/=lib/foundry-random/src/",
      "@ethereum-vault-connector/=node_modules/ethereum-vault-connector/",
      "@pendle/core-v2/=node_modules/@pendle/core-v2/",
      "@chainlink/=node_modules/@chainlink/",
      "@eth-optimism/=node_modules/@eth-optimism/",
      "@morpho-org/=node_modules/@morpho-org/",
      "@prb/test/=lib/foundry-random/lib/prb-test/src/",
      "@scroll-tech/=node_modules/@scroll-tech/",
      "CramBit/=lib/foundry-random/lib/CramBit/",
      "base64-sol/=node_modules/base64-sol/",
      "crambit/=lib/foundry-random/lib/CramBit/src/",
      "ethereum-vault-connector/=node_modules/ethereum-vault-connector/",
      "foundry-random/=lib/foundry-random/src/",
      "openzeppelin/=node_modules/ethereum-vault-connector/lib/openzeppelin-contracts/contracts/",
      "prb-test/=lib/foundry-random/lib/prb-test/src/",
      "solidity-bytes-utils/=lib/foundry-random/lib/solidity-bytes-utils/contracts/",
      "src/=lib/foundry-random/src/"
    ],
    "optimizer": {
      "enabled": true,
      "runs": 1000000
    },
    "metadata": {
      "useLiteralContent": false,
      "bytecodeHash": "ipfs",
      "appendCBOR": true
    },
    "outputSelection": {
      "*": {
        "*": [
          "evm.bytecode",
          "evm.deployedBytecode",
          "devdoc",
          "userdoc",
          "metadata",
          "abi"
        ]
      }
    },
    "evmVersion": "cancun",
    "viaIR": false,
    "libraries": {}
  }
}}