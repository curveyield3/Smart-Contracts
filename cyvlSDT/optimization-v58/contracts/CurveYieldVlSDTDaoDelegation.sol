// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.28;

import {Ownable, Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {ICurveYieldvlSDTLocker, BoostLane, BoostAction, BoostCall} from "./interfaces/ICurveYield.sol";

/// @notice Independent owner of the Locker's reserved DAO delegation lane.
contract CurveYieldVlSDTDaoDelegation is Ownable2Step {
    ICurveYieldvlSDTLocker public immutable LOCKER;

    constructor(address daoOwner, address locker) Ownable(daoOwner) {
        require(locker != address(0));
        LOCKER = ICurveYieldvlSDTLocker(locker);
    }

    function delegateReservedBoost(uint256 amount, uint256 endtime, address recipient)
        external onlyOwner returns (uint256 expiry) {
        BoostCall[] memory calls = new BoostCall[](1);
        calls[0] = BoostCall(BoostAction.Delegate, abi.encode(BoostLane.Dao, amount, endtime, recipient));
        return LOCKER.merchantExecute(calls)[0];
    }
}
