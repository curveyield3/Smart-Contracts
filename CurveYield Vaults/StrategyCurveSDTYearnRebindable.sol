// SPDX-License-Identifier: MIT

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
 *
 */
pragma solidity ^0.8.20;

/**
 * @title StrategyCurveSDTYearnRebindable
 * @notice SDT -> Curve SDT/WETH LP -> immutable constructor-selected CurveGlobal factory Yearn V2 vault.
 * @dev Derived from the byte-preserved V9 strategy for use with the dedicated CurveYieldVaultSDTETH vault.
 *      The Beefy vault mints shares against the actual NAV change after deposit(),
 *      so the depositor bears the entry conversion cost, not existing shareholders.
 *      balanceOf() quotes the SDT obtainable by redeeming held LP and Yearn V2 shares;
 *      this already includes Curve's one-sided exit fee in the share value.
 *
 *      The associated vault independently charges its immutable withdrawal fee
 *      (deploy with 50 bps), with its 20% admin / 80% shareholder fee split and
 *      100% administrator payment on the final share withdrawal.
 *      No synthetic NAV markup, levy, or insurance reserve.
 *
 *      Curve LP execution is protected by the external historical-oracle
 *      bounds guard at an owner-configurable 0.5–4% (default 1%); the returned minimums are passed to Curve.
 *      External Yearn redemption liquidity, Curve execution and asset price
 *      changes remain beyond the strategy's control. Share redemptions receive
 *      actual proportional proceeds; the strategy transfers SDT directly and retains the shareholder fee.
 */
import "@openzeppelin-4/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin-4/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin-4/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin-4/contracts/access/Ownable2Step.sol";
import "@openzeppelin-4/contracts/utils/math/Math.sol";

interface ICurveSDTWETHV6 {
    function coins(uint256 i) external view returns (address);
    function calc_withdraw_one_coin(uint256 lpShares, uint256 i) external view returns (uint256);
    function add_liquidity(uint256[2] calldata amounts, uint256 minLp) external returns (uint256);
    function remove_liquidity_one_coin(uint256 lpShares, uint256 i, uint256 minSDT) external returns (uint256);
}

interface ICurveLiquidityBoundsSDTV7 {
    function quoteDeposit(address pool, uint8 coinIndex, uint256 amount, uint16 slippageBps)
        external view returns (uint256 estimate, uint256 minOut);
    function quoteWithdraw(address pool, uint8 coinIndex, uint256 lpAmount, uint16 slippageBps)
        external view returns (uint256 estimate, uint256 minOut);
}

/// @notice Yearn V2 Vault (the actual vault type deployed by CurveGlobal/Yearn registry).
/// @dev Not ERC4626. It exposes token(), pricePerShare() and SHARE-denominated withdraw().
interface IYearnSDTLPV9 is IERC20 {
    function token() external view returns (address);
    function pricePerShare() external view returns (uint256);
    function decimals() external view returns (uint256);
    function deposit(uint256 amount, address recipient) external returns (uint256);
    function withdraw(uint256 maxShares, address recipient, uint256 maxLoss) external returns (uint256);
}

interface IBeefySDTVaultV6 {
    function adminFeeReceiver() external view returns (address);
}

contract StrategyCurveSDTYearnRebindable is ReentrancyGuard, Ownable2Step {
    using SafeERC20 for IERC20;

    address public constant SDT = 0x73968b9a57c6E53d41345FD57a6E6ae27d6CDB2F;
    address public constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address public constant CURVE_LP = 0xA19bf6fBf05624282cb6ed498f4761f22e084Edd;
    uint8 private constant SDT_INDEX = 1;
    uint16 public CURVE_LP_SLIPPAGE_BPS = 100; // Default 1%; owner-configurable from 0.5% to 4%.

    address public immutable vault;
    address public constant want = SDT;
    ICurveSDTWETHV6 public constant curve = ICurveSDTWETHV6(CURVE_LP);
    IYearnSDTLPV9 public immutable yearn;
    ICurveLiquidityBoundsSDTV7 public curveLiquidityGuard;
    IERC20 private constant sdt = IERC20(SDT);
    IERC20 private constant lp = IERC20(CURVE_LP);
    uint256 private constant yearnShareUnit = 1e18;
    uint256 public constant PERFORMANCE_FEE_BPS = 1_000;

    // Yearn LP-per-share PPS, never the wrapper's SDT conversion rate.
    uint256 public highWatermarkPPS;
    // LP growth already present when new Yearn shares were acquired since
    // the last harvest. Exclude it so fresh principal cannot become yield.
    uint256 private excludedGrowthLP;
    event YieldHarvested(uint256 pps, uint256 yearnShares, uint256 lpAmount, uint256 sdtAmount);
    event PerformanceFeePaid(address indexed receiver, uint256 yearnShares, uint256 sdtAmount);

    event Invested(uint256 sdtIn, uint256 curveLpOut, uint256 yearnSharesOut);
    event Withdrawn(uint256 grossSDT, uint256 lpBurned, uint256 yearnSharesBurned);

    error NotVault();
    error BadDependency();
    error InvalidCurveSlippageBps();
    error InsufficientRedemptionLiquidity();

    modifier onlyVault() {
        if (msg.sender != vault) revert NotVault();
        _;
    }

    /// @param vault_ Expected CREATE address of CurveYieldVaultSDTETH (deploy strategy first).
    /// @param yearn_ Yearn V2 vault returned by CurveGlobal.createNewVaultsAndStrategies() for SDT/WETH LP.
    /// @param curveGuard_ Existing CurvePairOracleBoundsV6 deployment used for guarded Curve liquidity.
    constructor(address vault_, address yearn_, address curveGuard_, address initialOwner_) {
        _transferOwnership(initialOwner_);
        if (block.chainid != 1 || vault_ == address(0) || yearn_.code.length == 0
            || curveGuard_.code.length == 0 || CURVE_LP.code.length == 0) {
            revert BadDependency();
        }
        ICurveSDTWETHV6 pool = ICurveSDTWETHV6(CURVE_LP);
        if (pool.coins(0) != WETH || pool.coins(SDT_INDEX) != SDT || IYearnSDTLPV9(yearn_).token() != CURVE_LP) {
            revert BadDependency();
        }
        vault = vault_;
        yearn = IYearnSDTLPV9(yearn_);
        if (IYearnSDTLPV9(yearn_).decimals() != 18) revert BadDependency();
        highWatermarkPPS = yearn.pricePerShare();
        curveLiquidityGuard = ICurveLiquidityBoundsSDTV7(curveGuard_);
        sdt.forceApprove(CURVE_LP, type(uint256).max);
        lp.forceApprove(yearn_, type(uint256).max);
    }

    event GuardRebound(address indexed previous,address indexed next);
    event CurveSlippageBpsChanged(uint16 previousBps, uint16 newBps);

    function setCurveLiquidityGuard(address next) external onlyOwner {
        emit GuardRebound(address(curveLiquidityGuard), next);
        curveLiquidityGuard = ICurveLiquidityBoundsSDTV7(next);
    }

    function setCurveSlippageBps(uint16 newBps) external onlyOwner {
        if (newBps < 50 || newBps > 400) revert InvalidCurveSlippageBps();
        emit CurveSlippageBpsChanged(CURVE_LP_SLIPPAGE_BPS, newBps);
        CURVE_LP_SLIPPAGE_BPS = newBps;
    }

    /// @dev Yearn V2 shares use pricePerShare, scaled by the vault share decimals.
    ///      The V2 vault does not implement ERC4626 previewRedeem.
    function _yearnSharesToLp(uint256 shares) private view returns (uint256) {
        return shares == 0 ? 0 : Math.mulDiv(shares, yearn.pricePerShare(), yearnShareUnit);
    }

    function totalCurveLp() public view returns (uint256) {
        return lp.balanceOf(address(this)) + _yearnSharesToLp(yearn.balanceOf(address(this)));
    }

    /** @notice Realizable SDT quote for the entire position, including one-sided Curve exit fees. */
    function balanceOf() public view returns (uint256) {
        uint256 lpAssets = totalCurveLp();
        return sdt.balanceOf(address(this)) +
            (lpAssets == 0 ? 0 : curve.calc_withdraw_one_coin(lpAssets, SDT_INDEX));
    }

    /// @notice The parent's post-investment delta NAV share minting charges entry costs to the depositor.
    /// @dev Both conversions must complete atomically; a failed Yearn deposit
    ///      reverts the entire transaction.
    function deposit() external onlyVault nonReentrant {
        uint256 amount = sdt.balanceOf(address(this));
        if (amount != 0) {
            uint256[2] memory amounts = [uint256(0), amount];
            (, uint256 minLpOut) = curveLiquidityGuard.quoteDeposit(
                CURVE_LP, SDT_INDEX, amount, CURVE_LP_SLIPPAGE_BPS
            );
            require(minLpOut != 0, "GUARD_LP_DUST");
            curve.add_liquidity(amounts, minLpOut);
        }
        uint256 availableLp = lp.balanceOf(address(this));
        if (availableLp == 0) return;
        uint256 sharesBefore = yearn.balanceOf(address(this));
        uint256 pps = yearn.pricePerShare();
        uint256 minted = yearn.deposit(availableLp, address(this));
        if (minted == 0) revert InsufficientRedemptionLiquidity();
        if (sharesBefore == 0) {
            // A fresh position has no prior Yearn appreciation or loss history.
            highWatermarkPPS = pps;
            excludedGrowthLP = 0;
        } else {
            uint256 watermark = highWatermarkPPS;
            if (pps > watermark) {
                excludedGrowthLP += Math.mulDiv(minted, pps - watermark, yearnShareUnit, Math.Rounding.Up);
            }
        }
        emit Invested(amount, availableLp, minted);
    }

    /// @dev Calculate only the positive PPS growth of the existing position,
    ///      excluding appreciation that preceded subsequent share acquisitions.
    function _yieldShares(uint256 held, uint256 pps, uint256 watermark, uint16 distributionBps) private view returns (uint256 shares, uint256 feeShares) {
        if (pps <= watermark) return (0, 0);
        uint256 unit = yearnShareUnit;
        uint256 growth = Math.mulDiv(held, pps - watermark, unit);
        uint256 excluded = excludedGrowthLP;
        if (growth <= excluded) return (0, 0);
        growth -= excluded;
        uint256 distributionLP = Math.mulDiv(growth, distributionBps, 10_000);
        shares = Math.mulDiv(distributionLP, unit, pps);
        // Charge only retained growth in Yearn shares; converted growth is taxed in SDT.
        feeShares = Math.mulDiv(Math.mulDiv(growth - distributionLP, unit, pps), PERFORMANCE_FEE_BPS, 10_000);
    }

    /// @notice Estimated SDT conversion of eligible, unharvested Yearn appreciation.
    function pendingYield(uint16 distributionBps) external view returns (uint256) {
        uint256 pps = yearn.pricePerShare();
        (uint256 shares,) = _yieldShares(yearn.balanceOf(address(this)), pps, highWatermarkPPS, distributionBps);
        uint256 lpAmount = Math.mulDiv(shares, pps, yearnShareUnit);
        uint256 gross = lpAmount == 0 ? 0 : curve.calc_withdraw_one_coin(lpAmount, SDT_INDEX);
        return gross - Math.mulDiv(gross, PERFORMANCE_FEE_BPS, 10_000);
    }

    /// @notice The vault alone may realize yield. Ordinary calls perform only
    ///      a PPS read and threshold comparison when harvest is not yet due.
    function harvestYield(uint16 distributionBps, uint16 thresholdBps, bool force)
        external onlyVault returns (uint256 amount)
    {
        uint256 pps = yearn.pricePerShare();
        uint256 watermark = highWatermarkPPS;
        if (pps <= watermark) return 0;
        if (!force && pps - watermark < Math.mulDiv(watermark, thresholdBps, 10_000, Math.Rounding.Up)) return 0;
        return _harvestDue(pps, watermark, distributionBps, force);
    }

    function _harvestDue(uint256 pps, uint256 watermark, uint16 distributionBps, bool force) private nonReentrant returns (uint256 amount) {
        uint256 held = yearn.balanceOf(address(this));
        (uint256 shares, uint256 feeShares) = _yieldShares(held, pps, watermark, distributionBps);
        if (shares == 0 && feeShares == 0 && !force && held != 0) {
            // Preserve sub-share rounding dust for a later harvest.
            return 0;
        }
        if (excludedGrowthLP != 0) excludedGrowthLP = 0;
        uint256 receivedLp;
        uint256 sdtFee;
        if (shares != 0) {
            // Use the same Yearn redemption and Curve execution as ordinary exits.
            receivedLp = _redeemYearn(shares, held);
            if (receivedLp == 0) revert InsufficientRedemptionLiquidity();
            amount = _removeLp(receivedLp, true);
            if (amount == 0) revert InsufficientRedemptionLiquidity();
            sdtFee = Math.mulDiv(amount, PERFORMANCE_FEE_BPS, 10_000);
            amount -= sdtFee;
            sdt.safeTransfer(vault, amount);
        }
        if (feeShares != 0 || sdtFee != 0) {
            address receiver = IBeefySDTVaultV6(vault).adminFeeReceiver();
            if (feeShares != 0) IERC20(address(yearn)).safeTransfer(receiver, feeShares);
            if (sdtFee != 0) sdt.safeTransfer(receiver, sdtFee);
            emit PerformanceFeePaid(receiver, feeShares, sdtFee);
        }
        // Both performance fees have been paid before advancing the watermark.
        // A failed redemption, conversion or fee transfer reverts the entire harvest.
        // A forced rate change retires any sub-share rounding dust to principal.
        highWatermarkPPS = pps;
        emit YieldHarvested(pps, shares, receivedLp, amount);
    }

    /// @dev Zero maxLoss and exact share redemption; preserve proportional growth exclusion.
    function _redeemYearn(uint256 shares, uint256 held) private returns (uint256 received) {
        received = yearn.withdraw(shares, address(this), 0);
        uint256 remaining = held - shares;
        if (yearn.balanceOf(address(this)) != remaining) revert InsufficientRedemptionLiquidity();
        uint256 excluded = excludedGrowthLP;
        if (excluded != 0) excludedGrowthLP = Math.mulDiv(excluded, remaining, held, Math.Rounding.Up);
    }

    /// @dev Quote the minimum guarded output for the actual LP amount.
    function _guardedMinSDT(uint256 lpAmount) private view returns (uint256 minimum) {
        (, minimum) = curveLiquidityGuard.quoteWithdraw(
            CURVE_LP, SDT_INDEX, lpAmount, CURVE_LP_SLIPPAGE_BPS
        );
        require(minimum != 0, "GUARD_SDT_DUST");
    }

    function _removeLp(uint256 lpAmount, bool guarded) private returns (uint256) {
        return curve.remove_liquidity_one_coin(lpAmount, SDT_INDEX, guarded ? _guardedMinSDT(lpAmount) : 0);
    }

    /// @notice Redeem the same proportional position for normal and emergency exits.
    /// @dev Normal exits use the external oracle guard; emergencies use the vault's net minimum.
    function withdraw(uint256 shares, uint256 supply, bool guarded, address recipient,
        uint256 feeBps, uint256 adminShareBps, address feeReceiver)
        external onlyVault nonReentrant returns (uint256 grossSDT, uint256 fee, uint256 adminPayment)
    {
        uint256 held = yearn.balanceOf(address(this));
        uint256 redeemedYearn = Math.mulDiv(held, shares, supply);
        uint256 redeemedLp = Math.mulDiv(lp.balanceOf(address(this)), shares, supply);
        grossSDT = Math.mulDiv(sdt.balanceOf(address(this)), shares, supply);
        if (redeemedYearn != 0) redeemedLp += _redeemYearn(redeemedYearn, held);
        if (redeemedLp != 0) grossSDT += _removeLp(redeemedLp, guarded);
        fee = Math.mulDiv(grossSDT, feeBps, 10_000);
        adminPayment = Math.mulDiv(fee, adminShareBps, 10_000);
        if (adminPayment != 0) sdt.safeTransfer(feeReceiver, adminPayment);
        sdt.safeTransfer(recipient, grossSDT - fee);
        // The shareholder fee remains in strategy NAV without a transfer.
        emit Withdrawn(grossSDT, redeemedLp, redeemedYearn);
    }

}
