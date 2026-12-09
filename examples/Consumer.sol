// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IHermesCore} from "../src/IHermesCore.sol";

/// Reads any HermesCore market as a USD price with 18 decimals, refusing stale readings.
contract HermesCoreConsumer {
    IHermesCore public constant HC = IHermesCore(0x4AcDa6a7fa4ff67e18e43107Eca09562E9Cdc74C);
    uint256 public constant MAX_AGE = 300; // seconds

    error Stale(uint32 perp, uint64 readAt);
    error NoReading(uint32 perp);

    /// @param perp the market's perp ID (markets.json); @param pxDecimals its pxDecimals (markets.json)
    function usd(uint32 perp, uint8 pxDecimals) external view returns (uint256 price1e18, uint64 readAt) {
        IHermesCore.Px memory p = HC.price(perp);
        if (p.raw == 0) revert NoReading(perp);
        if (block.timestamp > p.readAt + MAX_AGE) revert Stale(perp, p.readAt);
        return (uint256(p.raw) * 1e18 / (10 ** pxDecimals), p.readAt);
    }
}
