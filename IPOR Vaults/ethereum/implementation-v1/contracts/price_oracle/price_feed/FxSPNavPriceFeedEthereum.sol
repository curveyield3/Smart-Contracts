// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.30;

interface IFxSPNav {
    function nav() external view returns (uint256);
}

/// @notice Exposes the existing Ethereum fxSP USD NAV to the vault-specific IPOR price manager.
/// @dev Like IPOR's computed CurveStableSwapNGPriceFeed, this is not a Chainlink round.
///      The pool computes NAV using its own strategy accounting and oracle. No new pricing policy is added.
contract FxSPNavPriceFeedEthereum {
    address public constant FXSP = address(bytes20(hex"65c9a641afceb9c0e6034e558a319488fa0fa3be"));
    uint8 public constant decimals = 18;

    error InvalidNAV(uint256 nav);

    function latestRoundData() external view returns (uint80, int256, uint256, uint256, uint80) {
        uint256 nav = IFxSPNav(FXSP).nav();
        if (nav == 0 || nav > uint256(type(int256).max)) revert InvalidNAV(nav);
        return (0, int256(nav), 0, 0, 0);
    }
}
