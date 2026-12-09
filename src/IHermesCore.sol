// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title IHermesCore
/// @notice Hyperliquid's mark prices on Elysium (chain 99901), read on-chain from HyperCore and carried by Elysium's
///         native bridge. Relay: 0x4AcDa6a7fa4ff67e18e43107Eca09562E9Cdc74C. Price = raw / 10^pxDecimals (see markets.json).
///         Best effort, not audited: always check `readAt` and reject stale readings.
interface IHermesCore {
    struct Px {
        uint64 raw;            // Hyperliquid's mark in its own format (0: no reading)
        uint64 hyperCoreBlock; // the HyperCore block it was read at
        uint64 readAt;         // when it was read on HyperEVM (unix seconds)
        uint64 arrivedAt;      // when it landed on Elysium (unix seconds)
    }

    /// The newest reading of `perp`.
    function price(uint32 perp) external view returns (Px memory);

    /// How many readings `perp` has.
    function readings(uint32 perp) external view returns (uint256 n);

    /// The `i`-th reading of `perp` (0 = the oldest).
    function reading(uint32 perp, uint256 i) external view returns (Px memory);

    /// The first reading of `perp` read after `t`, and whether it is provably the first such reading (`first`).
    function firstAfter(uint32 perp, uint64 t) external view returns (bool found, bool first, Px memory px, uint256 index);
}
