// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/// @notice Morpho Blue ABI-compatible structs. The field order and widths are immutable.
struct CYMarketParams {
    address loanToken;
    address collateralToken;
    address oracle;
    address irm;
    uint256 lltv;
}

struct CYMarket {
    uint128 totalSupplyAssets;
    uint128 totalSupplyShares;
    uint128 totalBorrowAssets;
    uint128 totalBorrowShares;
    uint128 lastUpdate;
    uint128 fee;
}

interface ICYIrm {
    function borrowRate(CYMarketParams memory params, CYMarket memory market) external returns (uint256);
    function borrowRateView(CYMarketParams memory params, CYMarket memory market) external view returns (uint256);
}

interface ICYMorpho {
    function accrueInterest(CYMarketParams calldata params) external;
    function market(bytes32 id) external view returns (CYMarket memory);
}

interface ICYYieldSource {
    function aprReady() external view returns (bool);
    function getAPR() external view returns (uint256);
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
 * https://curveyield.dao
 *
 * Note: curveyield.dao may require a Brave Browser or an Unstoppable Domains browser plugin to use.
 */
abstract contract CurveYieldIrmBase {
    uint256 public constant WAD = 1e18;
    uint256 public constant SECONDS_PER_YEAR = 365 days;
    uint256 public constant HARD_MAX_APR = 3.65e18; // 365% simple APR; NOT compounded APY.
    uint256 public constant HARD_MAX_SPY = HARD_MAX_APR / SECONDS_PER_YEAR;
    address public immutable MORPHO;

    error NotMorpho();
    error InvalidParameter();
    error NotOwner();

    constructor(address morpho_) {
        if (morpho_ == address(0) || morpho_.code.length == 0) revert InvalidParameter();
        MORPHO = morpho_;
    }

    modifier onlyMorpho() {
        if (msg.sender != MORPHO) revert NotMorpho();
        _;
    }

    function _id(CYMarketParams memory p) internal pure returns (bytes32) {
        return keccak256(abi.encode(p));
    }

    function _requireThisIrm(CYMarketParams memory p) internal view {
        if (p.irm != address(this)) revert InvalidParameter();
    }

    function _accrueExisting(CYMarketParams memory p) internal {
        if (ICYMorpho(MORPHO).market(_id(p)).lastUpdate != 0) {
            ICYMorpho(MORPHO).accrueInterest(p);
        }
    }

    function _utilization(CYMarket memory m) internal pure returns (uint256 u) {
        if (m.totalSupplyAssets == 0) return 0;
        u = uint256(m.totalBorrowAssets) * WAD / uint256(m.totalSupplyAssets);
        if (u > WAD) u = WAD;
    }

    function _toSpy(uint256 apr) internal pure returns (uint256) {
        if (apr > HARD_MAX_APR) apr = HARD_MAX_APR;
        return apr / SECONDS_PER_YEAR;
    }

}
