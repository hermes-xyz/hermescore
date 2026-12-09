// node examples/read.mjs [ASSET ...]   prints HermesCore's latest prices (needs: npm i viem)
import { createPublicClient, http } from "viem";
import fs from "node:fs";

const { relay, markets } = JSON.parse(fs.readFileSync(new URL("../markets.json", import.meta.url)));
const client = createPublicClient({ transport: http("https://rpc.elysium.kinetiq.xyz") });
const abi = [{ type: "function", name: "price", stateMutability: "view", inputs: [{ name: "perp", type: "uint32" }],
  outputs: [{ type: "tuple", components: [{ name: "raw", type: "uint64" }, { name: "hyperCoreBlock", type: "uint64" },
  { name: "readAt", type: "uint64" }, { name: "arrivedAt", type: "uint64" }] }] }];

const want = process.argv.slice(2).map((a) => a.toUpperCase());
const list = want.length ? markets.filter((m) => want.includes(m.asset.toUpperCase())) : markets;
const now = Math.floor(Date.now() / 1000);
for (const m of list) {
  const px = await client.readContract({ address: relay, abi, functionName: "price", args: [m.perp] });
  console.log(`${m.asset.padEnd(9)} ${String(Number(px.raw) / 10 ** m.pxDecimals).padStart(14)}  ${now - Number(px.readAt)} s old`);
}
