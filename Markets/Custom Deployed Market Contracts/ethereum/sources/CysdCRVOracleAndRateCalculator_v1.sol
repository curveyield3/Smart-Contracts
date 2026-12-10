// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface ICysdCRV {
    function previewRedeem(uint256 shares) external view returns (uint256);
    function getAPY() external view returns (uint256);
}

interface ISdCrvPool {
    function price_oracle() external view returns (uint256);
}

/// @notice Net CRV value per cysdCRV share and yield-based target rate for LlamaLend V2.
/// @dev Adapted from CurveYield's deployed CysdFXSOracle (Fraxtal
/// 0x197cbc1244373e1f7dae7fcea4ca5a95aa9fe40a) and Curve's stateless
/// SfrxUSDRateCalculator (Ethereum 0x696A3ef2855e56DbB6A3492ac8bD41Fc5567D6B8).
/// previewRedeem applies the vault's native withdrawal fee calculation.
contract CysdCRVOracleAndRateCalculator {
    ICysdCRV private constant VAULT =
        ICysdCRV(address(bytes20(hex"b594ee3514865d7c7eb009af4abe9ab491e9f1e0")));
    ISdCrvPool private constant POOL =
        ISdCrvPool(address(bytes20(hex"ca0253a98d16e9c1e3614cafda19318ee69772d0")));

    function price() public view returns (uint256) {
        return VAULT.previewRedeem(1e18) * POOL.price_oracle() / 1e18;
    }

    function price_w() external view returns (uint256) {
        return price();
    }

    /// @notice 70% of the vault's observed annual yield, in per-second WAD units.
    /// @dev Curve's existing dynamic monetary policy applies its native target-rate bounds.
    function rate() public view returns (uint256) {
        return VAULT.getAPY() * 7 / (10 * 365 days);
    }

    function rate_w() external view returns (uint256) {
        return rate();
    }
}
