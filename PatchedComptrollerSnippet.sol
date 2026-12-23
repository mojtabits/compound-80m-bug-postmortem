// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title Educational Patched Snippet — Proposal 64 Fix (`>=`) & Safety Cap
 * @author Mojtaba Ghadimi (@mojtabit)
 * @notice Demonstrates the inclusive boundary fix (`>=`) and an explicit invariant guard
 *         preventing unintended retrospective reward inflation.
 */
contract PatchedRewardAccountingExample {
    uint256 public constant COMP_INITIAL_INDEX = 1e36;

    mapping(address => uint256) public marketSupplyIndex;
    mapping(address => mapping(address => uint256)) public supplierIndex;
    mapping(address => uint256) public accruedRewards;

    function initializeMarket(address market) external {
        marketSupplyIndex[market] = COMP_INITIAL_INDEX;
    }

    /// @dev PATCHED: Uses `>=` so newly migrated markets with supplyIndex == COMP_INITIAL_INDEX
    ///      properly initialize uninitialized users (`userIndex == 0`) to COMP_INITIAL_INDEX.
    function calculateSupplierDeltaPatched(
        address market,
        address supplier,
        uint256 supplierBalance
    ) external returns (uint256 rewardDelta) {
        uint256 supplyIndex = marketSupplyIndex[market];
        uint256 userIndex = supplierIndex[market][supplier];
        supplierIndex[market][supplier] = supplyIndex;

        // [FIXED]: Inclusive boundary check (`>=`)
        if (userIndex == 0 && supplyIndex >= COMP_INITIAL_INDEX) {
            userIndex = COMP_INITIAL_INDEX;
        }

        uint256 deltaIndex = supplyIndex - userIndex;
        rewardDelta = (supplierBalance * deltaIndex) / 1e36;
        accruedRewards[supplier] += rewardDelta;
    }
}
