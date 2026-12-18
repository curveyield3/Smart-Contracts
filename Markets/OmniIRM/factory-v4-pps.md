# Fraxtal Omni IRM Factory V4

Based on the explorer-verified Markets Worker V3 deployment, 0xa3780fcbc4421a4bee91fb37e0c58471a8e25ec1. Template IDs 0–5 keep their existing constructor layouts and behavior. Template 0 is renamed in the new source to `CurveYieldCollateralYieldStreamingIRMV4`. This cannot rename already deployed contracts. Template 6 adds `CurveYieldHistoricalCollateralYieldIRMV2` from the Fraxtal fork-qualified realized-PPS IRM.

Template 6 constructor data, in order (352 bytes): `abi.encode(address morpho, address collateral, address ppsSource, bytes4 ppsSelector, uint256 shareSample, uint256 minYieldShare, uint256 kinkYieldShare, uint256 maxYieldShare, uint256 kinkUtilization, uint256 minApr, uint256 maxApr)`. Fractions are WAD; APR ceiling is 1,000%, and the separate yield-share ceiling is 300%. Zero share sample calls the selector with no argument; nonzero adds one fixed ABI word. Return one positive fixed-scale integer within uint128.

This source does not modify the live factory, immutable market IDs, or the Worker. A public deployment would require deploying and authorizing the new factory then separately configuring Markets to use it and encode option 6. An existing TriggerMaster can impose its own lower limit; this qualification targets the direct Morpho path.
