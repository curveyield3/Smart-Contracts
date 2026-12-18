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



import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable, Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";

contract CurveYieldVlSDTToken is ERC20, Ownable2Step {
    address public locker;

    error ZeroAddress();
    error LockerAlreadySet();
    error OnlyLocker();

    event LockerSet(address indexed locker);

    constructor(address initialOwner_) ERC20("CurveYield vlSDT", "cyvlSDT") Ownable(initialOwner_) {
        if (initialOwner_ == address(0)) revert ZeroAddress();
    }

    /// @notice Change the authorized locker; existing token balances remain unchanged.
    function setLocker(address locker_) external onlyOwner {
        if (locker_ == address(0) || locker_.code.length == 0) revert ZeroAddress();
        locker = locker_;
        emit LockerSet(locker_);
    }

    function mint(address receiver, uint256 amount) external {
        if (msg.sender != locker) revert OnlyLocker();
        _mint(receiver, amount);
    }

    /// @notice The authorized locker burns only tokens approved by the migrating holder.
    function burnFrom(address account, uint256 amount) external {
        if (msg.sender != locker) revert OnlyLocker();
        _spendAllowance(account, msg.sender, amount);
        _burn(account, amount);
    }
}
