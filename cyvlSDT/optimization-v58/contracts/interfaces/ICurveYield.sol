// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.28;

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
 * Documentation: https://docs.curveyield.com
 * dApp: https://curveyield.online
 * GitHub: https://github.com/curveyield
 *
 * Decentralized links may have limited or delayed availability during periods of high network activity:
 * https://curveyield.eth.limo
 * https://curveyield.dao
 *
 * Note: curveyield.dao may require a Brave Browser or an Unstoppable Domains browser plugin to use.
 */

interface ICurveYieldVlSDTToken {
    function mint(address receiver, uint256 amount) external;
    function burnFrom(address account, uint256 amount) external;
    function balanceOf(address account) external view returns (uint256);
    function totalSupply() external view returns (uint256);
}

interface ICurveYieldvlSDTStaking {
    function updateRewards() external;
    function stake(uint256 amount) external;
    function withdrawImmediate(uint256 amount, address receiver) external returns (uint256 received);
    function claimRewardsSelf() external;
    function activeBalance(address user) external view returns (uint256);
    function getRewardTokens() external view returns (address[] memory);
    function earned(address user, address token) external view returns (uint256);
}

// Commercial calls use a closed set of typed operations, never arbitrary targets.
enum BoostLane { None, Merchant, Dao }

interface ICurveYieldvlSDTLocker {
    function deposit(uint256 amount, address receiver) external returns (uint256 minted);
    function owner() external view returns (address);
    function marketState() external view returns (address marketplace, uint256 managedListingId,
        address merchant, address vlBoost);
    function forwardRevenue() external returns (uint256 usdcSent, uint256 sdtSent);
    function claimAndForwardRevenue() external returns (uint256 usdcSent, uint256 sdtSent);
    function boostCapacity(BoostLane lane) external view returns (uint256 cap, uint256 used, uint256 available);
    function executeBoost(uint256 amount, uint256 endtime, address recipient) external returns (uint256 expiry);
    function merchantSaleState() external view
        returns (address marketplace, uint256 cap, uint256 available);
    function listingTerms() external view returns (uint256 maxWeeks, uint256 minAmount);
    function syncListing(uint256 desired, uint256 price, uint256 maxWeeks) external;
}
