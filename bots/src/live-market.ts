import { readFileSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
import {
  createPublicClient,
  createWalletClient,
  defineChain,
  encodeAbiParameters,
  http,
  keccak256,
  parseEther,
  toBytes,
} from "viem";
import { privateKeyToAccount } from "viem/accounts";
import { baseSepolia } from "viem/chains";

type Hex = `0x${string}`;
type Address = `0x${string}`;

const env = Object.fromEntries(
  readFileSync(resolve(process.cwd(), "../.env"), "utf8")
    .split(/\r?\n/)
    .filter((line) => line && !line.startsWith("#") && line.includes("="))
    .map((line) => {
      const at = line.indexOf("=");
      return [line.slice(0, at).trim(), line.slice(at + 1).trim().replace(/^['"]|['"]$/g, "")];
    }),
);
const required = (name: string) => {
  const value = env[name];
  if (!value) throw new Error(`Missing ${name}`);
  return value;
};
const address = (name: string) => required(name) as Address;
const key = (name: string) => required(name) as Hex;

const unichain = defineChain({
  id: 1301,
  name: "Unichain Sepolia",
  nativeCurrency: { name: "Ether", symbol: "ETH", decimals: 18 },
  rpcUrls: { default: { http: [required("UNICHAIN_SEPOLIA_RPC_URL")] } },
});
const lasna = defineChain({
  id: 5_318_007,
  name: "Reactive Lasna",
  nativeCurrency: { name: "lREACT", symbol: "lREACT", decimals: 18 },
  rpcUrls: { default: { http: [required("LASNA_RPC_URL")] } },
});
const baseAccount = privateKeyToAccount(key("BASE_SEPOLIA_PRIVATE_KEY"));
const uniAccount = privateKeyToAccount(key("UNICHAIN_SEPOLIA_PRIVATE_KEY"));
if (baseAccount.address.toLowerCase() !== uniAccount.address.toLowerCase()) {
  throw new Error("Base and Unichain deployer addresses must match to create one market ID");
}

const base = createPublicClient({ chain: baseSepolia, transport: http(required("BASE_SEPOLIA_RPC_URL")) });
const uni = createPublicClient({ chain: unichain, transport: http(required("UNICHAIN_SEPOLIA_RPC_URL")) });
const reactive = createPublicClient({ chain: lasna, transport: http(required("LASNA_RPC_URL")) });
const baseWallet = createWalletClient({ account: baseAccount, chain: baseSepolia, transport: http(required("BASE_SEPOLIA_RPC_URL")) });
const uniWallet = createWalletClient({ account: uniAccount, chain: unichain, transport: http(required("UNICHAIN_SEPOLIA_RPC_URL")) });

const tokenAbi = [
  { type: "function", name: "faucet", stateMutability: "nonpayable", inputs: [], outputs: [] },
  { type: "function", name: "approve", stateMutability: "nonpayable", inputs: [{ name: "spender", type: "address" }, { name: "amount", type: "uint256" }], outputs: [{ name: "", type: "bool" }] },
  { type: "function", name: "balanceOf", stateMutability: "view", inputs: [{ name: "account", type: "address" }], outputs: [{ name: "", type: "uint256" }] },
] as const;
const marketAbi = [
  { type: "function", name: "createMarket", stateMutability: "nonpayable", inputs: [{ name: "watchChainId", type: "uint256" }, { name: "watchContract", type: "address" }, { name: "topic0", type: "uint256" }, { name: "conditionData", type: "bytes" }, { name: "deadline", type: "uint64" }, { name: "salt", type: "bytes32" }], outputs: [{ name: "marketId", type: "bytes32" }] },
  { type: "function", name: "bet", stateMutability: "nonpayable", inputs: [{ name: "marketId", type: "bytes32" }, { name: "yes", type: "bool" }, { name: "amount", type: "uint128" }], outputs: [] },
  { type: "function", name: "claim", stateMutability: "nonpayable", inputs: [{ name: "marketId", type: "bytes32" }], outputs: [{ name: "payout", type: "uint256" }] },
  { type: "function", name: "lateRefund", stateMutability: "view", inputs: [{ name: "marketId", type: "bytes32" }, { name: "bettor", type: "address" }], outputs: [{ name: "", type: "uint256" }] },
  { type: "function", name: "markets", stateMutability: "view", inputs: [{ name: "marketId", type: "bytes32" }], outputs: [{ name: "watchChainId", type: "uint256" }, { name: "watchContract", type: "address" }, { name: "topic0", type: "uint256" }, { name: "conditionHash", type: "bytes32" }, { name: "deadline", type: "uint64" }, { name: "eventTime", type: "uint64" }, { name: "closed", type: "bool" }, { name: "outcome", type: "bool" }, { name: "totalYes", type: "uint256" }, { name: "totalNo", type: "uint256" }, { name: "validYes", type: "uint256" }, { name: "validNo", type: "uint256" }] },
] as const;
const referenceAbi = [{ type: "function", name: "decide", stateMutability: "nonpayable", inputs: [{ name: "marketId", type: "bytes32" }, { name: "outcome", type: "bool" }], outputs: [] }] as const;
const deskAbi = [{ type: "function", name: "marketRoutes", stateMutability: "view", inputs: [{ name: "marketId", type: "bytes32" }], outputs: [{ name: "watchChainId", type: "uint256" }, { name: "watchContract", type: "address" }, { name: "topic0", type: "uint256" }, { name: "deadline", type: "uint64" }, { name: "closeRequested", type: "bool" }] }] as const;

const baseMarket = address("BASE_MARKET_ADDRESS");
const uniMarket = address("UNICHAIN_MARKET_ADDRESS");
const baseKusd = address("BASE_KUSD_ADDRESS");
const uniKusd = address("UNICHAIN_KUSD_ADDRESS");
const uniReference = address("UNICHAIN_REFERENCE_POOL_ADDRESS");
const desk = address("FLYNCH_DESK_ADDRESS");
const decisionTopic = keccak256(toBytes("Decision(bytes32,bool,uint256)"));
const conditionData = encodeAbiParameters([{ type: "bool" }], [true]);
const deadline = BigInt(Math.floor(Date.now() / 1000) + 1_800);
const salt = keccak256(toBytes(`FLYNCH-LIVE-${Date.now()}`));
const marketId = keccak256(encodeAbiParameters(
  [{ type: "address" }, { type: "bytes32" }, { type: "uint256" }, { type: "address" }, { type: "uint256" }, { type: "bytes32" }, { type: "uint64" }],
  [baseAccount.address, salt, 1301n, uniReference, BigInt(decisionTopic), keccak256(conditionData), deadline],
));
const result: Record<string, unknown> = { createdAt: new Date().toISOString(), marketId, deadline: Number(deadline), transactions: {} };
const transactions = result.transactions as Record<string, Hex>;
const sleep = (ms: number) => new Promise((done) => setTimeout(done, ms));

async function blockWithRetry(client: typeof base | typeof uni, blockHash: Hex) {
  for (let attempt = 0; attempt < 10; attempt++) {
    try {
      return await client.getBlock({ blockHash });
    } catch (error) {
      if (attempt === 9) throw error;
      await sleep(500);
    }
  }
  throw new Error("Block lookup failed");
}

async function send(label: string, side: "base" | "uni", request: Record<string, unknown>) {
  const wallet = side === "base" ? baseWallet : uniWallet;
  const client = side === "base" ? base : uni;
  const hash = await (wallet.writeContract as (value: Record<string, unknown>) => Promise<Hex>)(request);
  transactions[label] = hash;
  await client.waitForTransactionReceipt({ hash, confirmations: 1 });
  console.log(`${label}: ${hash}`);
  return hash;
}

for (const [side, client, wallet, token, market] of [
  ["base", base, baseWallet, baseKusd, baseMarket],
  ["uni", uni, uniWallet, uniKusd, uniMarket],
] as const) {
  const balance = await client.readContract({ address: token, abi: tokenAbi, functionName: "balanceOf", args: [wallet.account.address] });
  if (balance < parseEther("1000")) await send(`${side}Faucet`, side, { address: token, abi: tokenAbi, functionName: "faucet" });
  await send(`${side}Approve`, side, { address: token, abi: tokenAbi, functionName: "approve", args: [market, 2n ** 256n - 1n] });
  await send(`${side}CreateMarket`, side, { address: market, abi: marketAbi, functionName: "createMarket", args: [1301n, uniReference, BigInt(decisionTopic), conditionData, deadline, salt] });
}

for (let attempt = 0; attempt < 90; attempt++) {
  const route = await reactive.readContract({ address: desk, abi: deskAbi, functionName: "marketRoutes", args: [marketId] });
  if (route[3] === deadline) break;
  if (attempt === 89) throw new Error("Reactive Desk did not track the market within three minutes");
  await sleep(2_000);
}
await send("baseHonestBet", "base", { address: baseMarket, abi: marketAbi, functionName: "bet", args: [marketId, true, parseEther("100")] });
await send("uniHonestBet", "uni", { address: uniMarket, abi: marketAbi, functionName: "bet", args: [marketId, false, parseEther("100")] });
const decisionHash = await send("decision", "uni", { address: uniReference, abi: referenceAbi, functionName: "decide", args: [marketId, true] });
const decisionReceipt = await uni.getTransactionReceipt({ hash: decisionHash });
await sleep(1_100);
const lateBetHash = await send("baseLateBet", "base", { address: baseMarket, abi: marketAbi, functionName: "bet", args: [marketId, true, parseEther("50")] });
const lateBetReceipt = await base.getTransactionReceipt({ hash: lateBetHash });
const decisionBlock = await blockWithRetry(uni, decisionReceipt.blockHash);
const lateBetBlock = await blockWithRetry(base, lateBetReceipt.blockHash);
const eventTime = decisionBlock.timestamp;
if (lateBetBlock.timestamp <= eventTime) {
  throw new Error(`Late bet timestamp ${lateBetBlock.timestamp} did not follow event ${eventTime}`);
}

let baseState = await base.readContract({ address: baseMarket, abi: marketAbi, functionName: "markets", args: [marketId] });
let uniState = await uni.readContract({ address: uniMarket, abi: marketAbi, functionName: "markets", args: [marketId] });
for (let attempt = 0; !baseState[6] || !uniState[6]; attempt++) {
  if (attempt === 44) throw new Error("Cross-chain market close did not land in time");
  await sleep(2_000);
  baseState = await base.readContract({ address: baseMarket, abi: marketAbi, functionName: "markets", args: [marketId] });
  uniState = await uni.readContract({ address: uniMarket, abi: marketAbi, functionName: "markets", args: [marketId] });
}
const lateRefund = await base.readContract({ address: baseMarket, abi: marketAbi, functionName: "lateRefund", args: [marketId, baseAccount.address] });
if (lateRefund !== parseEther("50")) throw new Error(`Expected 50 kUSD late refund, received ${lateRefund}`);
await send("baseClaim", "base", { address: baseMarket, abi: marketAbi, functionName: "claim", args: [marketId] });
await send("uniClaim", "uni", { address: uniMarket, abi: marketAbi, functionName: "claim", args: [marketId] });

result.eventTime = Number(eventTime);
result.lateRefundKusd = Number(lateRefund / 10n ** 18n);
result.baseClosed = baseState[6];
result.unichainClosed = uniState[6];
result.outcome = baseState[7];
writeFileSync(resolve(process.cwd(), "../evidence/live-market.json"), `${JSON.stringify(result, null, 2)}\n`);
console.log(JSON.stringify(result, null, 2));
