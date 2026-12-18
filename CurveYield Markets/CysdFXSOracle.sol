// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface IVaultSharePrice {
    function getPricePerFullShare() external view returns (uint256);
}

interface ICurvePoolOracle {
    function price_oracle(uint256 i) external view returns (uint256);
}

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
 * https://curveyield.dao -  may require a Brave Browser or an Unstoppable Domains browser plugin to use
 */
contract CysdFXSOracle {
    IVaultSharePrice private constant VAULT =
        IVaultSharePrice(address(bytes20(hex"d1aad66d481d449c4d79f736fe456d261ac9bd5b")));
    ICurvePoolOracle private constant SDFXS_WFRAX =
        ICurvePoolOracle(address(bytes20(hex"3df1658e3e76d14ef3c4d410829ea7575bb83b9b")));
    ICurvePoolOracle private constant TRIFXS =
        ICurvePoolOracle(address(bytes20(hex"a0d3911349e701a1f49c1ba2dda34b4ce9636569")));
    ICurvePoolOracle private constant FRXUSD_CRVUSD =
        ICurvePoolOracle(address(bytes20(hex"63eb7846642630456707c3efbb50a03c79b89d81")));

    function price() public view returns (uint256 p) {
        p = VAULT.getPricePerFullShare();
        p = p * SDFXS_WFRAX.price_oracle(0) / 1e18;
        p = p * TRIFXS.price_oracle(1) / 1e18;
        p = p * FRXUSD_CRVUSD.price_oracle(0) / 1e18;
    }

    function price_w() external view returns (uint256) {
        return price();
    }
}
