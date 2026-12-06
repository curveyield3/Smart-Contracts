// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.30;

interface IGoldOmniRouter {
    struct SimpleOracle { address oracleAddress; bytes4 readFunctionID; bytes requiredInputs; bool invert; uint8 rateDecimals; }
    struct SimpleHop { uint16 poolType; address tokenOut; address swapContract; bytes32 poolId; bytes poolData; SimpleOracle oracle; }
    function routeLength(address tokenIn, address tokenOut) external view returns (uint256);
    function routeHop(address tokenIn, address tokenOut, uint256 index) external view returns (SimpleHop memory);
    function guardedMinOut(address tokenIn, address tokenOut, uint256 amountIn) external view returns (uint256);
    function setRouteConfig(address tokenIn, address tokenOut, SimpleHop[] calldata pathway, uint16 fee, uint16 slippage) external;
    function owner() external view returns (address);
}

interface IGoldPriceFeed {
    function decimals() external view returns (uint8);
    function latestRoundData() external view returns (uint80, int256, uint256, uint256, uint80);
}

abstract contract GoldDeploymentConfig {
    address internal constant FACTORY = 0xcd05909C4A1F8E501e4ED554cEF4Ed5E48D9b852;
    address internal constant DAO_FEE_RECIPIENT = address(bytes20(hex"f6a9bd8f6dc537675d499ac1ca14f2c55d8b5569"));
    address internal constant PAXG = 0x45804880De22913dAFE09f4980848ECE6EcbAf78;
    address internal constant PAXGY = 0x6c6494Fd9962eB98B94ffA48F6679058F820700e;
    address internal constant SPOKE = 0x115aF1C2db26cD8ECa3f29055E4E424AF4edF616;
    address internal constant MORPHO = 0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb;
    address internal constant ROUTER = address(bytes20(hex"a4a533025fef8d3446e7cb8a434824e1ee865b00"));
    address internal constant PAXG_USD_FEED = address(bytes20(hex"214ed9da11d2fbe465a6fc601a91e62ebec1a0d6"));
    bytes32 internal constant POOL_ID = 0x6c25f6775e3c89341a08deee7c93ea8980a241760b88a69ab6320126adea0d36;
    uint256 internal constant DAO_PACKAGE_INDEX = 2;
    uint256 internal constant DAO_MANAGEMENT_BPS = 50;
    uint256 internal constant CURATOR_MANAGEMENT_BPS = 50;
    uint256 internal constant CURATOR_PERFORMANCE_BPS = 1000;
    uint256 internal constant WITHDRAW_FEE_WAD = 1e15;
    uint256 internal constant DEPOSIT_FEE_WAD = 1e15;
    uint16 internal constant TARGET_LTV = 8200;

    function _checkPriceFeed(address feed) internal view {
        (, int256 answer,, uint256 updatedAt,) = IGoldPriceFeed(feed).latestRoundData();
        require(answer > 0 && updatedAt != 0 && updatedAt <= block.timestamp, "invalid feed");
        require(IGoldPriceFeed(feed).decimals() <= 18, "price decimals");
    }

    function _checkRoutes() internal view {
        IGoldOmniRouter router = IGoldOmniRouter(ROUTER);
        require(router.routeLength(PAXG, PAXGY) == 1 && router.routeLength(PAXGY, PAXG) == 1, "gold routes missing");
        IGoldOmniRouter.SimpleHop memory forward = router.routeHop(PAXG, PAXGY, 0);
        IGoldOmniRouter.SimpleHop memory reverse = router.routeHop(PAXGY, PAXG, 0);
        require(forward.poolType == 3 && reverse.poolType == 3 && forward.poolId == POOL_ID && reverse.poolId == POOL_ID, "wrong pool");
        require(forward.tokenOut == PAXGY && reverse.tokenOut == PAXG, "wrong output");
        require(router.guardedMinOut(PAXG, PAXGY, 1e18) > 0 && router.guardedMinOut(PAXGY, PAXG, 1e18) > 0, "route price");
    }
}
