{{
  "language": "Solidity",
  "sources": {
    "contracts/price_oracle/price_feed/USDPriceFeed.sol": {
      "content": "// SPDX-License-Identifier: BUSL-1.1\npragma solidity 0.8.26;\n\nimport {IPriceFeed} from \"./IPriceFeed.sol\";\n\n/// @title UsdPriceFeed\n/// @notice A price feed implementation that always returns 1 USD in 8 decimals\n/// @dev Can be used as a fallback for this stablecoin which does not have a price feed on a particular chain\ncontract USDPriceFeed is IPriceFeed {\n    \n    /// @notice The number of decimals used in price values\n    // solhint-disable-next-line const-name-snakecase\n    uint8 public constant override decimals = 8;\n\n    /// @notice Returns the latest price data for this feed\n    /// @dev Always returns 1 USD with 8 decimals precision (1e8)\n    /// @return roundId The round ID (always 0)\n    /// @return price The price in USD with 8 decimals (1e8 = $1.00)\n    /// @return startedAt The timestamp when the round started (always 0)\n    /// @return time The timestamp when the round was updated (always 0) \n    /// @return answeredInRound The round ID in which the answer was computed (always 0)\n    function latestRoundData()\n        external\n        view\n        returns (uint80 roundId, int256 price, uint256 startedAt, uint256 time, uint80 answeredInRound)\n    {\n        return (0, 1e8, 0, 0, 0);\n    }\n}\n"
    },
    "contracts/price_oracle/price_feed/IPriceFeed.sol": {
      "content": "// SPDX-License-Identifier: BUSL-1.1\npragma solidity 0.8.26;\n\n/// @title Interface for custom calculating the latest price of an asset, expressed in USD, standard like Chainlink's AggregatorV3Interface\n/// @dev If from some reason price feed is not supported on blockchain, it is possible to implement custom price feed here\ninterface IPriceFeed {\n    /// @notice Returns the number of decimals of the price\n    /// @return The number of decimals of the price\n    function decimals() external view returns (uint8);\n\n    /// @notice Returns the latest price of an asset, expressed in USD\n    /// @return roundId The round ID from which the data was retrieved\n    /// @return price The latest price of the asset, expressed in USD, with 8 decimals\n    /// @return startedAt Timestamp of the start of the round\n    /// @return time Timestamp of the data of the round\n    /// @return answeredInRound The round ID from which the answer was retrieved\n    /// @dev Notice! The price is expressed always in 8 decimals.\n    function latestRoundData()\n        external\n        view\n        returns (uint80 roundId, int256 price, uint256 startedAt, uint256 time, uint80 answeredInRound);\n}\n"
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