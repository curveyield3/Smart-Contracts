// SPDX-License-Identifier: UNLICENSED
/**
 * @title CurveYield System Component
 * @notice CurveYield is a decentralized NGO building optimized DeFi systems for the good of all.
 *
 * @dev CurveYield integrates specialized AMM infrastructure, tokenized yield strategies, credit
 * markets, and protocol-owned liquidity into a unified, capital-efficient liquidity stack governed
 * by an open, international DAO community.
 *
 * Protocol operations are enhanced by cross-chain bridging and messaging, MEV capture systems,
 * off-chain to on-chain automation, and peer-to-peer data networks.
 *
 * This contract is one component of the CurveYield system.
 *
 * CurveYield uses proven DeFi primitives where possible and adds targeted coordination and
 * capital-efficiency-enhancing contracts where needed. Users and integrators must review
 * CurveYield documentation before use.
 *
 * Learn more:
 * dApp: https://curveyield.com & https://curveyield.org
 *
 * Decentralized links may have limited or delayed availability during periods of high network activity:
 * https://curveyield.eth.limo
 * https://curveyield.dao
 *
 * Note: curveyield.dao may require a Brave Browser or an Unstoppable Domains browser plugin to use.
 */
pragma solidity 0.8.30;

import {IPriceFeed} from "./IPriceFeed.sol";

interface IPAXGyPriceCapAdapter {
    function latestAnswer() external view returns (int256);
    function decimals() external view returns (uint8);
    function BASE_TO_USD_AGGREGATOR() external view returns (address);
}

/// @notice IPOR-compatible read-only view of Aave's existing PAXGy capped USD price.
/// @dev The round metadata belongs to the underlying PAXG/USD aggregator only.
///      The capped PAXGy answer has no independent Chainlink round or timestamp;
///      this wrapper does not attest to the freshness of the PAXGy exchange rate.
contract CurveYieldPAXGyPriceFeed is IPriceFeed {
    IPAXGyPriceCapAdapter public constant SOURCE = IPAXGyPriceCapAdapter(address(bytes20(hex"8e39de6366ab0bc3e9ff6a116f366736bf0d8a9e")));

    function decimals() external view override returns (uint8) {
        return SOURCE.decimals();
    }

    function latestRoundData() external view override returns (
        uint80 roundId, int256 price, uint256 startedAt, uint256 time, uint80 answeredInRound
    ) {
        (roundId,, startedAt, time, answeredInRound) = IPriceFeed(SOURCE.BASE_TO_USD_AGGREGATOR()).latestRoundData();
        price = SOURCE.latestAnswer();
    }
}
