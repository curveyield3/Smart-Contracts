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
 * https://curveyield.dao -  may require a Brave Browser or an Unstoppable Domains browser plugin to use
 *
 */
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable, Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ICurveYieldvlSDTStaking} from "./interfaces/ICurveYield.sol";
import {ICurveYieldOmniRouter} from "./interfaces/ICurveYieldOmniRouter.sol";
import {ICurveYieldvlSDTLocker} from "./interfaces/ICurveYield.sol";

interface IRevenueBeefyVault {
    function adminFeeReceiver() external view returns (address);
}

/// @notice Dedicated cyvlSDT revenue-staking strategy with PPS compounding.
contract CurveYieldRevenueStrategyV8 is
    Ownable2Step,
    Pausable,
    ReentrancyGuard
{
    using SafeERC20 for IERC20;

    uint256 internal constant BPS = 10_000;
    uint256 public constant MAX_PERFORMANCE_FEE_BPS = 900;
    uint256 public constant MAX_CALL_FEE_BPS = 100;
    uint256 public constant MAX_TOTAL_HARVEST_FEE_BPS = 1_000;

    address public immutable vault;
    IERC20 public immutable WANT;
    IERC20 public immutable SDT;
    ICurveYieldvlSDTStaking public immutable REVENUE_STAKING;

    address public constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    ICurveYieldOmniRouter public immutable OMNI_ROUTER;
    ICurveYieldvlSDTLocker public immutable LOCKER;

    uint16 public immutable performanceFeeBps;
    uint16 public immutable callFeeBps;

    // Existing cySDCRV strategy profit-lock pattern; fixed 48-hour period.
    uint256 public constant lockDuration = 48 hours;
    uint256 public lastHarvest;
    uint256 public totalLocked;

    error ZeroAddress();
    error ZeroAmount();
    error NotVault();
    error InvalidFee();
    error InsufficientWithdrawable(uint256 requested, uint256 available);

    event Deposit(uint256 amount);
    event Withdraw(uint256 requested, uint256 grossUnstaked, uint256 sent);
    event Harvest(address indexed caller, uint256 grossWant, uint256 callerFee, uint256 performanceFee);

    constructor(
        address initialOwner_,
        address vault_,
        address want_,
        address sdt_,
        address revenueStaking_,
        address locker_,
        address omniRouter_,
        uint16 performanceFeeBps_,
        uint16 callFeeBps_
    ) Ownable(initialOwner_) {
        if (
            initialOwner_ == address(0) || vault_ == address(0) || want_ == address(0)
                || sdt_ == address(0)
                || revenueStaking_ == address(0) || locker_ == address(0) || omniRouter_ == address(0)
        ) revert ZeroAddress();
        if (
            performanceFeeBps_ > MAX_PERFORMANCE_FEE_BPS
                || callFeeBps_ > MAX_CALL_FEE_BPS
        ) revert InvalidFee();
        vault = vault_;
        WANT = IERC20(want_);
        SDT = IERC20(sdt_);
        REVENUE_STAKING = ICurveYieldvlSDTStaking(revenueStaking_);
        LOCKER = ICurveYieldvlSDTLocker(locker_);
        OMNI_ROUTER = ICurveYieldOmniRouter(omniRouter_);
        performanceFeeBps = performanceFeeBps_;
        callFeeBps = callFeeBps_;
        WANT.forceApprove(revenueStaking_, type(uint256).max);
        SDT.forceApprove(locker_, type(uint256).max);
        SDT.forceApprove(omniRouter_, type(uint256).max);
        IERC20(USDC).forceApprove(omniRouter_, type(uint256).max);
    }

    modifier onlyVault() {
        if (msg.sender != vault) revert NotVault();
        _;
    }

    function want() external view returns (address) {
        return address(WANT);
    }

    /// @notice The vault transfers principal directly to this strategy.
    function deposit() external onlyVault whenNotPaused {
        _depositIdle();
    }

    /// @notice Settle directly to the recipient, without any withdrawal fee.
    function withdraw(uint256 amount, address receiver) external onlyVault nonReentrant {
        uint256 idle = Math.min(amount, WANT.balanceOf(address(this)));
        if (idle != 0) WANT.safeTransfer(receiver, idle);
        uint256 unstaked = amount - idle;
        if (unstaked != 0) {
            uint256 received = REVENUE_STAKING.withdrawImmediate(unstaked, receiver);
            if (received != unstaked) revert InsufficientWithdrawable(unstaked, received);
        }
        if (IERC20(vault).totalSupply() == 0) totalLocked = 0;
        emit Withdraw(amount, unstaked, amount);
    }

    function grossBalanceOf() public view returns (uint256) {
        return WANT.balanceOf(address(this)) + REVENUE_STAKING.activeBalance(address(this));
    }

    function _lockProfit(uint256 amount) private {
        if (amount == 0) return;
        totalLocked = lockedProfit() + amount;
        lastHarvest = block.timestamp;
    }

    function lockedProfit() public view returns (uint256) {
        uint256 elapsed = block.timestamp - lastHarvest;
        uint256 remaining = elapsed < lockDuration ? lockDuration - elapsed : 0;
        return Math.mulDiv(totalLocked, remaining, lockDuration);
    }

    function harvest() external nonReentrant whenNotPaused returns (uint256 grossWant) {
        grossWant = _harvest(msg.sender);
    }

    function harvest(address callFeeRecipient) external nonReentrant whenNotPaused returns (uint256 grossWant) {
        if (callFeeRecipient == address(0)) revert ZeroAddress();
        grossWant = _harvest(callFeeRecipient);
    }

    function balanceOf() public view returns (uint256) {
        // Principal and realized profit, less the portion still unlocking.
        uint256 gross = grossBalanceOf();
        return gross - Math.min(gross, lockedProfit());
    }

    /// @notice Conservatively value rewards before they are actually harvested.
    /// @dev Does not require a not-yet-configured USDC->SDT or SDT->cyvlSDT route.
    ///      Unavailable USDC pricing contributes zero rather than blocking vault deposits.
    function estimatedUnharvestedWant() external view returns (uint256 estimatedWant) {
        uint256 count = REVENUE_STAKING.rewardTokenCount();
        bool sdtObserved;
        for (uint256 i; i < count; ++i) {
            address token = REVENUE_STAKING.rewardTokens(i);
            if (token == address(0)) continue;
            uint256 held = token == address(WANT) ? 0 : IERC20(token).balanceOf(address(this));
            uint256 amount = REVENUE_STAKING.earned(address(this), token) + held;
            if (amount == 0) continue;
            if (token == address(WANT) || token == address(SDT)) {
                // The Locker issues 1 cyvlSDT per input SDT, even when it diverts a PoL share.
                estimatedWant += amount;
                if (token == address(SDT)) sdtObserved = true;
            } else if (token == USDC) {
                try OMNI_ROUTER.guardedMinOut(USDC, address(SDT), amount) returns (uint256 quotedSdt) {
                    estimatedWant += quotedSdt;
                } catch {}
            }
        }
        if (!sdtObserved) {
            uint256 heldSdt = SDT.balanceOf(address(this));
            estimatedWant += heldSdt;
        }
    }

    function panic() external onlyOwner nonReentrant {
        if (!paused()) _pause();
        uint256 active = REVENUE_STAKING.activeBalance(address(this));
        if (active != 0) {
            uint256 received = REVENUE_STAKING.withdrawImmediate(active, address(this));
            if (received != active) revert InsufficientWithdrawable(active, received);
        }
    }

    function setPaused(bool next) external onlyOwner nonReentrant {
        if (next == paused()) return;
        if (next) _pause();
        else {
            _unpause();
            _depositIdle();
        }
    }

    function _harvest(address callFeeRecipient) internal returns (uint256 grossWant) {
        uint256 beforeWant = WANT.balanceOf(address(this));
        REVENUE_STAKING.claimRewardsSelf();

        uint256 count = REVENUE_STAKING.rewardTokenCount();
        bool convertUSDC;
        for (uint256 i; i < count; ++i) {
            address token = REVENUE_STAKING.rewardTokens(i);
            if (token == USDC && token != address(WANT)) convertUSDC = true;
            // SDT and unknown assets remain untouched until the single conversion below.
        }
        if (convertUSDC) _convertHeldUSDC();
        // Deposit SDT received directly and from the guarded USDC swap exactly once.
        _depositHeldSDT();

        uint256 afterWant = WANT.balanceOf(address(this));
        grossWant = afterWant - beforeWant;
        uint256 callerFee;
        uint256 performanceFee;
        if (grossWant != 0) {
            if (callFeeBps != 0) {
                callerFee = Math.mulDiv(grossWant, callFeeBps, BPS);
                if (callerFee != 0) WANT.safeTransfer(callFeeRecipient, callerFee);
            }
            if (performanceFeeBps != 0) {
                performanceFee = Math.mulDiv(grossWant, performanceFeeBps, BPS);
                if (performanceFee != 0) WANT.safeTransfer(IRevenueBeefyVault(vault).adminFeeReceiver(), performanceFee);
            }
        }
        _lockProfit(grossWant - callerFee - performanceFee);
        _depositIdle();
        emit Harvest(callFeeRecipient, grossWant, callerFee, performanceFee);
    }

    function _convertHeldUSDC() internal {
        uint256 amount = IERC20(USDC).balanceOf(address(this));
        if (amount == 0) return;
        uint256 guarded;
        try OMNI_ROUTER.guardedMinOut(USDC, address(SDT), amount) returns (uint256 minimum) {
            guarded = minimum;
        } catch { return; } // Missing route is non-blocking and leaves USDC liquid.
        if (guarded == 0) return;
        try OMNI_ROUTER.swapExactInput(
            USDC, address(SDT), amount, guarded, address(this), block.timestamp
        ) returns (uint256) {} catch { return; }
    }

    function _depositHeldSDT() internal {
        uint256 amount = SDT.balanceOf(address(this));
        if (amount == 0) return;
        // The router oracle is gross whole-token output per input, scaled by 1e18.
        // Both SDT and WANT have 18 decimals. An optional route must not block harvest.
        try OMNI_ROUTER.price_oracle(address(SDT), address(WANT)) returns (uint256 rate) {
            if (rate > 1.03e18) {
                uint256 minimum = Math.mulDiv(amount, 103, 100, Math.Rounding.Ceil);
                try OMNI_ROUTER.swapExactInput(
                    address(SDT), address(WANT), amount, minimum, address(this), block.timestamp
                ) returns (uint256) { return; } catch {}
            }
        } catch {}
        LOCKER.deposit(amount, address(this));
    }

    function _depositIdle() internal {
        uint256 amount = WANT.balanceOf(address(this));
        if (amount == 0) return;
        REVENUE_STAKING.stake(amount);
        emit Deposit(amount);
    }



}
