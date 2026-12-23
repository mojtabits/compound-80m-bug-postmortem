// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title Educational Post-Mortem Snippet — Compound Proposal 62 Boundary Bug (2021)
 * @author Mojtaba Ghadimi (@mojtabit)
 * @notice STRICTLY FOR DEFENSIVE SECURITY & AUDIT EDUCATION.
 *         Illustrates how a single strict operator (`>` instead of `>=`) leaves
 *         `supplierIndex` uninitialized at 0 during market migration, inflating deltaIndex.
 */
contract VulnerableRewardAccountingExample {
    uint256 public constant COMP_INITIAL_INDEX = 1e36;

    mapping(address => uint256) public marketSupplyIndex;
    mapping(address => mapping(address => uint256)) public supplierIndex;
    mapping(address => uint256) public accruedRewards;

    function initializeMarket(address market) external {
        marketSupplyIndex[market] = COMP_INITIAL_INDEX;
    }

    /// @dev VULNERABLE: When marketSupplyIndex[market] == COMP_INITIAL_INDEX (1e36),
    ///      the strict check `supplyIndex > COMP_INITIAL_INDEX` evaluates to FALSE!
    function calculateSupplierDeltaVulnerable(
        address market,
        address supplier,
        uint256 supplierBalance
    ) external returns (uint256 rewardDelta) {
        uint256 supplyIndex = marketSupplyIndex[market];
        uint256 userIndex = supplierIndex[market][supplier];
        supplierIndex[market][supplier] = supplyIndex;

        // [CRITICAL BUG]: `>` instead of `>=` fails when supplyIndex == COMP_INITIAL_INDEX
        if (userIndex == 0 && supplyIndex > COMP_INITIAL_INDEX) {
            userIndex = COMP_INITIAL_INDEX;
        }

        // If userIndex remained 0, deltaIndex becomes 1e36 - 0 = 1e36!
        uint256 deltaIndex = supplyIndex - userIndex;
        rewardDelta = (supplierBalance * deltaIndex) / 1e36;
        accruedRewards[supplier] += rewardDelta;
    }
}
