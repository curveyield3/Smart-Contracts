// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ReentrancyGuardTransient} from "@openzeppelin/contracts/utils/ReentrancyGuardTransient.sol";

/// @notice Distributes merchant-owned ERC-20 proceeds in kind, without touching escrow principal.
contract FXNBoostFeeSplitter is ReentrancyGuardTransient {
    using SafeERC20 for IERC20;
    uint256 private constant BPS = 10_000;

    address public immutable owner;
    address public immutable stakeDaoSafe;
    address public immutable curveYieldSafe;
    uint16 public stakeDaoBps = 8_000;

    error InvalidConfiguration();
    error Unauthorized();
    event SplitRatioSet(uint16 stakeDaoBps);
    event Distributed(address indexed token, uint256 toStakeDao, uint256 toCurveYield);

    constructor(address owner_, address stakeDaoSafe_, address curveYieldSafe_) {
        if (owner_ == address(0) || stakeDaoSafe_ == address(0) || curveYieldSafe_ == address(0)
            || stakeDaoSafe_ == curveYieldSafe_ || stakeDaoSafe_ == address(this) || curveYieldSafe_ == address(this))
            revert InvalidConfiguration();
        owner = owner_;
        stakeDaoSafe = stakeDaoSafe_;
        curveYieldSafe = curveYieldSafe_;
    }

    function setStakeDaoBps(uint16 ratio) external {
        if (msg.sender != owner) revert Unauthorized();
        if (ratio > BPS) revert InvalidConfiguration();
        stakeDaoBps = ratio;
        emit SplitRatioSet(ratio);
    }

    function distribute(IERC20 token) external nonReentrant {
        uint256 total = token.balanceOf(address(this));
        if (total == 0) return;
        uint256 dao = Math.mulDiv(total, stakeDaoBps, BPS);
        uint256 curveYield = total - dao;
        if (dao != 0) token.safeTransfer(stakeDaoSafe, dao);
        if (curveYield != 0) token.safeTransfer(curveYieldSafe, curveYield);
        emit Distributed(address(token), dao, curveYield);
    }
}
