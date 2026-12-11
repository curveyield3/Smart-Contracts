// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {FXMintBalanceFuse} from "./fxmint/FXMintBalanceFuse.sol";
import {IFXMintManagerVault} from "./fxmint/FXMintLTVManager.sol";
import {ConvexFXGaugeSupplyFuse} from "./convex/ConvexFXGaugeSupplyFuse.sol";

/// @notice USD-denominated, non-transferable accounting view, not a token or custody contract.
/// @dev Same NFT-accounting pattern as cyavKAT. The existing net-equity reader
///      still executes in the vault's storage context. Its former market 49 accrual is zero.
contract FXMintNetEquityAccountingAdapter is FXMintBalanceFuse {
    string public constant name = "FXMint Net Equity";
    string public constant symbol = "FXMint NAV";
    uint8 public constant decimals = 18;

    constructor(address vault_, address pool_, address wbtc_, address fxusd_)
        FXMintBalanceFuse(vault_, pool_, wbtc_, fxusd_) {}

    function balanceOf() public pure override returns (uint256) {
        return 0;
    }

    function balanceOf(address account) external view returns (uint256) {
        if (account != VAULT) return 0;
        return abi.decode(
            IFXMintManagerVault(VAULT).read(VERSION, abi.encodeCall(this.netEquityUsd, ())).data,
            (uint256)
        );
    }
}

/// @notice Read-only shares staked in the bound vault's Convex personal vault.
/// @dev Units are fxSP shares; use the same fxSP NAV feed for this adapter and idle fxSP.
contract ConvexFxSPAccountingAdapter {
    uint256 public constant MARKET_ID = 17;
    string public constant name = "Convex Staked fxSP";
    string public constant symbol = "Convex fxSP";
    uint8 public constant decimals = 18;
    address public immutable VAULT;
    ConvexFXGaugeSupplyFuse public immutable CONVEX;

    constructor(address vault_, address convex_) {
        VAULT = vault_;
        CONVEX = ConvexFXGaugeSupplyFuse(convex_);
    }

    function balanceOf() external pure returns (uint256) {
        return 0;
    }

    function balanceOf(address account) external view returns (uint256) {
        return account == VAULT ? CONVEX.stakedBalanceOf(account) : 0;
    }
}
