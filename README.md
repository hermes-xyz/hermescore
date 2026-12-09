# HermesCore

Hyperliquid's mark prices on Elysium, read on-chain from HyperCore and stored for good, at a cost that stays nearly flat however many markets it carries.

**64 markets live:** crypto, US stocks and ETFs, indexes, commodities, FX, and Korean, Japanese and Chinese stocks. Any contract or wallet on Elysium can read them.

Built and run by [HERMES](https://hermesliquid.xyz), which uses it for its 500x–1000x perps.

## Addresses

| | Chain | Address |
|---|---|---|
| **Relay** (read this) | Elysium (99901) | `0x4AcDa6a7fa4ff67e18e43107Eca09562E9Cdc74C` |
| Beacon | HyperEVM (999) | `0x34F13C5F1EaC992913467f2a6C1aDd07AF477eB2` |

## How it works

1. **Read on-chain on HyperEVM.** The beacon reads Hyperliquid's mark prices straight from HyperCore's read precompile (`0x806`). No off-chain oracle, no signatures.
2. **Carried by Elysium's own bridge.** The beacon sends every price in one message through Elysium's native inbox (a retryable ticket). It lands about 10 seconds later.
3. **Stored as one record per update.** The relay keeps each update whole, as one small contract whose code is the data. Nothing is stored per market, so 64 markets cost about the same as 8.

**Who can write:** only the beacon, through the bridge. Nobody can make up a price; whoever triggers an update only chooses *when* it is read, not *what* it says. Messages that arrive too late are skipped, so a price cannot be held back and used later.

**History:** every reading of every market is kept, in order, for good. `firstAfter(perp, t)` returns the first reading after any time, with proof that none came before it.

## Reading a price

Each reading is:

```solidity
struct Px {
    uint64 raw;            // Hyperliquid's mark, in its own format
    uint64 hyperCoreBlock; // the HyperCore block it was read at
    uint64 readAt;         // when it was read on HyperEVM (unix seconds)
    uint64 arrivedAt;      // when it landed on Elysium (unix seconds)
}
```

**Price = `raw / 10^pxDecimals`**, with `pxDecimals` from the table below (Hyperliquid's `6 − szDecimals`).

### Solidity

```solidity
import {IHermesCore} from "./src/IHermesCore.sol";

contract Example {
    IHermesCore constant HC = IHermesCore(0x4AcDa6a7fa4ff67e18e43107Eca09562E9Cdc74C);

    /// BTC in USD with 18 decimals; reverts when the reading is older than 5 minutes.
    function btcUsd() external view returns (uint256) {
        IHermesCore.Px memory p = HC.price(0);                  // perp 0 = BTC
        require(p.raw != 0 && block.timestamp - p.readAt <= 300, "stale");
        return uint256(p.raw) * 1e18 / 10;                      // BTC: pxDecimals 1
    }
}
```

### TypeScript (viem)

```ts
import { createPublicClient, http } from "viem";

const client = createPublicClient({ transport: http("https://rpc.elysium.kinetiq.xyz") });
const abi = [{ type: "function", name: "price", stateMutability: "view", inputs: [{ name: "perp", type: "uint32" }],
  outputs: [{ type: "tuple", components: [{ name: "raw", type: "uint64" }, { name: "hyperCoreBlock", type: "uint64" },
  { name: "readAt", type: "uint64" }, { name: "arrivedAt", type: "uint64" }] }] }] as const;

const px = await client.readContract({ address: "0x4AcDa6a7fa4ff67e18e43107Eca09562E9Cdc74C", abi, functionName: "price", args: [159] });
console.log("HYPE", Number(px.raw) / 1e4, "read", new Date(Number(px.readAt) * 1000).toISOString());
```

### Command line (Foundry)

```sh
cast call 0x4AcDa6a7fa4ff67e18e43107Eca09562E9Cdc74C "price(uint32)(uint64,uint64,uint64,uint64)" 0 --rpc-url https://rpc.elysium.kinetiq.xyz
```

### Other reads

| Function | Returns |
|---|---|
| `price(uint32 perp)` | the newest reading |
| `readings(uint32 perp)` | how many readings the market has |
| `reading(uint32 perp, uint256 i)` | the i-th reading (0 = oldest) |
| `firstAfter(uint32 perp, uint64 t)` | the first reading read after `t`: `(found, first, px, index)`; `first` proves no earlier reading came after `t` |
| `feed()` | update count, epochs, the latest HyperCore block and read time, and the market list in order |

The full list is in [`markets.json`](markets.json) and [`markets.csv`](markets.csv); the interface is in [`src/IHermesCore.sol`](src/IHermesCore.sol).

## Rules for integrators

- **Always check `readAt`, and reject stale readings.** Updates come every one to two minutes, more often when prices move.
- **Markets with trading hours still move off-hours.** The price is Hyperliquid's mark, and Hyperliquid trades stocks, indexes and FX around the clock. Apply the underlying market's hours yourself if you need them.
- **A market Hyperliquid delists keeps its last price.** It is still re-read on every update, so its `readAt` looks fresh. Check Hyperliquid's listing status, not only the time.
- **`raw = 0` means no reading** in that update for that market.
- **Best effort, no uptime promise, not audited.** Use it at your own risk and design for a stale feed.

## The 64 markets

Price = `raw ÷` the last column.

| Place | Asset | Name | Category | Hyperliquid coin | Perp ID | Divide raw by |
|---|---|---|---|---|---|---|
| 0 | HYPE | Hyperliquid | Crypto | `HYPE` | 159 | 10,000 |
| 1 | BTC | Bitcoin | Crypto | `BTC` | 0 | 10 |
| 2 | ETH | Ethereum | Crypto | `ETH` | 1 | 100 |
| 3 | NEAR | NEAR Protocol | Crypto | `NEAR` | 74 | 100,000 |
| 4 | ZEC | Zcash | Crypto | `ZEC` | 214 | 10,000 |
| 5 | SOL | Solana | Crypto | `SOL` | 5 | 10,000 |
| 6 | GOLD | Gold | Commodity | `xyz:GOLD` | 10003 | 100 |
| 7 | NVDA | NVIDIA | US stock / ETF | `xyz:NVDA` | 10002 | 1,000 |
| 8 | XYZ100 | XYZ100 US tech index | Index | `xyz:XYZ100` | 10000 | 100 |
| 9 | ANT | Anthropic | US stock / ETF | `xyz:ANT` | 10138 | 10,000 |
| 10 | SP500 | S&P 500 | Index | `xyz:SP500` | 10052 | 1,000 |
| 11 | SKHX | SK hynix (KRX) | Korea stock | `xyz:SKHX` | 10022 | 1,000 |
| 12 | MU | Micron | US stock / ETF | `xyz:MU` | 10015 | 1,000 |
| 13 | BRENTOIL | Brent crude | Commodity | `xyz:BRENTOIL` | 10049 | 10,000 |
| 14 | GOOGL | Alphabet | US stock / ETF | `xyz:GOOGL` | 10012 | 1,000 |
| 15 | SILVER | Silver | Commodity | `xyz:SILVER` | 10026 | 10,000 |
| 16 | CL | WTI crude | Commodity | `xyz:CL` | 10029 | 1,000 |
| 17 | SPCX | SpaceX | US stock / ETF | `xyz:SPCX` | 10076 | 10,000 |
| 18 | SKHY | SK hynix ADS | US stock / ETF | `xyz:SKHY` | 10099 | 10,000 |
| 19 | DRAM | Roundhill Memory ETF | US stock / ETF | `xyz:DRAM` | 10065 | 100,000 |
| 20 | SOXL | Semis Bull 3x ETF | US stock / ETF | `xyz:SOXL` | 10107 | 10,000 |
| 21 | SNDK | Sandisk | US stock / ETF | `xyz:SNDK` | 10016 | 1,000 |
| 22 | ENA | Ethena | Crypto | `ENA` | 122 | 1,000,000 |
| 23 | XRP | XRP | Crypto | `XRP` | 25 | 1,000,000 |
| 24 | TSLA | Tesla | US stock / ETF | `xyz:TSLA` | 10001 | 1,000 |
| 25 | NBIS | Nebius | US stock / ETF | `xyz:NBIS` | 10086 | 10,000 |
| 26 | CRCL | Circle | US stock / ETF | `xyz:CRCL` | 10018 | 1,000 |
| 27 | AAPL | Apple | US stock / ETF | `xyz:AAPL` | 10009 | 1,000 |
| 28 | META | Meta | US stock / ETF | `xyz:META` | 10008 | 1,000 |
| 29 | PUMP | Pump.fun | Crypto | `PUMP` | 200 | 1,000,000 |
| 30 | INTC | Intel | US stock / ETF | `xyz:INTC` | 10005 | 10,000 |
| 31 | NET | Cloudflare | US stock / ETF | `xyz:NET` | 10110 | 10,000 |
| 32 | SMSN | Samsung Electronics | Korea stock | `xyz:SMSN` | 10034 | 1,000 |
| 33 | XMR | Monero | Crypto | `XMR` | 224 | 1,000 |
| 34 | LIT | Lighter | Crypto | `LIT` | 223 | 1,000,000 |
| 35 | VVV | Venice | Crypto | `VVV` | 178 | 10,000 |
| 36 | NATGAS | Natural gas | Commodity | `xyz:NATGAS` | 10031 | 100,000 |
| 37 | MSTR | Strategy | US stock / ETF | `xyz:MSTR` | 10017 | 1,000 |
| 38 | UNITREE | Unitree Robotics | China stock | `xyz:UNITREE` | 10104 | 10,000 |
| 39 | AMZN | Amazon | US stock / ETF | `xyz:AMZN` | 10013 | 1,000 |
| 40 | EWY | MSCI South Korea ETF | US stock / ETF | `xyz:EWY` | 10047 | 1,000 |
| 41 | AMD | AMD | US stock / ETF | `xyz:AMD` | 10014 | 1,000 |
| 42 | AAVE | Aave | Crypto | `AAVE` | 28 | 10,000 |
| 43 | STRK | Starknet | Crypto | `STRK` | 113 | 100,000 |
| 44 | ADA | Cardano | Crypto | `ADA` | 65 | 1,000,000 |
| 45 | EUR | EUR/USD | FX | `xyz:EUR` | 10025 | 100,000 |
| 46 | MSFT | Microsoft | US stock / ETF | `xyz:MSFT` | 10010 | 1,000 |
| 47 | ORCL | Oracle | US stock / ETF | `xyz:ORCL` | 10011 | 1,000 |
| 48 | KPEPE | kPEPE (1000 PEPE) | Crypto | `kPEPE` | 15 | 1,000,000 |
| 49 | BNB | BNB | Crypto | `BNB` | 7 | 1,000 |
| 50 | CXMT | CXMT (ChangXin Memory) | China stock | `xyz:CXMT` | 10101 | 100,000 |
| 51 | TSM | TSMC ADR | US stock / ETF | `xyz:TSM` | 10023 | 1,000 |
| 52 | LINK | Chainlink | Crypto | `LINK` | 18 | 100,000 |
| 53 | JPY | USD/JPY | FX | `xyz:JPY` | 10024 | 10,000 |
| 54 | DOGE | Dogecoin | Crypto | `DOGE` | 12 | 1,000,000 |
| 55 | WLD | Worldcoin | Crypto | `WLD` | 31 | 100,000 |
| 56 | SOXS | Semis Bear 3x ETF | US stock / ETF | `xyz:SOXS` | 10147 | 100,000 |
| 57 | CBRS | Cerebras | US stock / ETF | `xyz:CBRS` | 10066 | 10,000 |
| 58 | ONDO | Ondo | Crypto | `ONDO` | 106 | 1,000,000 |
| 59 | ZRO | LayerZero | Crypto | `ZRO` | 46 | 100,000 |
| 60 | HOOD | Robinhood | US stock / ETF | `xyz:HOOD` | 10004 | 1,000 |
| 61 | PURRDAT | Hyperliquid Strategies | US stock / ETF | `xyz:PURRDAT` | 10060 | 1,000,000 |
| 62 | XPL | Plasma | Crypto | `XPL` | 203 | 1,000,000 |
| 63 | KIOXIA | Kioxia | Japan stock | `xyz:KIOXIA` | 10046 | 1,000 |

`xyz:` markets are HIP-3 markets on Hyperliquid's XYZ dex (perp ID = 10000 + asset index).

## License

MIT
