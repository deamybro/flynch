"use client";

import { useCallback, useEffect, useMemo, useState } from "react";
import { createPublicClient, createWalletClient, custom, defineChain, formatEther, http, parseEther } from "viem";
import { baseSepolia } from "viem/chains";
import { deployments, liveMarketId, maker, marketAbi, quoteBookAbi, riskAbi, riskEvidence, tokenAbi } from "../lib/protocol";

type NetworkKey = "base" | "unichain";
type Provider = { request(args: { method: string; params?: unknown[] }): Promise<unknown> };
declare global { interface Window { ethereum?: Provider } }
type Risk = { allocated: bigint; used: bigint; reserved: bigint; netBase: bigint; state: number; stateExpiry: bigint; epoch: bigint; restrictedMaxFill: bigint; voidAfterTime: bigint; voidThreshold: bigint };
type Market = { deadline: bigint; eventTime: bigint; closed: boolean; outcome: boolean; totalYes: bigint; totalNo: bigint; validYes: bigint; validNo: bigint };

const unichain = defineChain({ id: 1301, name: "Unichain Sepolia", nativeCurrency: { name: "Ether", symbol: "ETH", decimals: 18 }, rpcUrls: { default: { http: [deployments.unichain.rpc] } } });
const clients = {
  base: createPublicClient({ chain: baseSepolia, transport: http(deployments.base.rpc) }),
  unichain: createPublicClient({ chain: unichain, transport: http(deployments.unichain.rpc) }),
};
const stateNames = ["Normal", "Restricted", "Reduce only", "Frozen", "Recovery"];
const compact = (value: bigint) => Number(formatEther(value)).toLocaleString(undefined, { maximumFractionDigits: 2 });
const short = (value: string) => `${value.slice(0, 6)}…${value.slice(-4)}`;

export default function Home() {
  const [risks, setRisks] = useState<Partial<Record<NetworkKey, Risk>>>({});
  const [markets, setMarkets] = useState<Partial<Record<NetworkKey, Market>>>({});
  const [account, setAccount] = useState<`0x${string}`>();
  const [network, setNetwork] = useState<NetworkKey>("base");
  const [amount, setAmount] = useState("10");
  const [nonce, setNonce] = useState(() => String(Date.now()));
  const [status, setStatus] = useState("Connecting to testnets");
  const [txHash, setTxHash] = useState<`0x${string}`>();
  const selected = deployments[network];

  const refresh = useCallback(async () => {
    setStatus("Refreshing live contracts");
    const entries = await Promise.allSettled((["base", "unichain"] as const).map(async (key) => {
      const risk = await clients[key].readContract({ address: deployments[key].quota, abi: riskAbi, functionName: "riskOf", args: [maker] });
      const raw = await clients[key].readContract({ address: deployments[key].market, abi: marketAbi, functionName: "markets", args: [liveMarketId] });
      const market: Market = { deadline: raw[4], eventTime: raw[5], closed: raw[6], outcome: raw[7], totalYes: raw[8], totalNo: raw[9], validYes: raw[10], validNo: raw[11] };
      return { key, risk: risk as Risk, market };
    }));
    const nextRisks: Partial<Record<NetworkKey, Risk>> = {};
    const nextMarkets: Partial<Record<NetworkKey, Market>> = {};
    for (const entry of entries) if (entry.status === "fulfilled") { nextRisks[entry.value.key] = entry.value.risk; nextMarkets[entry.value.key] = entry.value.market; }
    setRisks(nextRisks); setMarkets(nextMarkets);
    setStatus(entries.some((entry) => entry.status === "rejected") ? "One RPC is delayed · retrying automatically" : `Live · ${new Date().toLocaleTimeString()}`);
  }, []);

  useEffect(() => { void refresh(); const timer = setInterval(() => void refresh(), 12_000); return () => clearInterval(timer); }, [refresh]);

  async function connect() {
    if (!window.ethereum) { setStatus("Install a browser wallet to transact"); return; }
    const accounts = await window.ethereum.request({ method: "eth_requestAccounts" }) as `0x${string}`[];
    setAccount(accounts[0]); setStatus(`Wallet connected · ${short(accounts[0])}`);
  }

  async function switchNetwork(key: NetworkKey) {
    if (!window.ethereum) throw new Error("Connect a browser wallet first");
    const target = deployments[key];
    try { await window.ethereum.request({ method: "wallet_switchEthereumChain", params: [{ chainId: target.hexId }] }); }
    catch {
      await window.ethereum.request({ method: "wallet_addEthereumChain", params: [{ chainId: target.hexId, chainName: target.name, nativeCurrency: { name: "Ether", symbol: "ETH", decimals: 18 }, rpcUrls: [target.rpc], blockExplorerUrls: [target.explorer] }] });
    }
  }

  async function runTx(label: string, address: `0x${string}`, abi: readonly unknown[], functionName: string, args: readonly unknown[] = []) {
    if (!window.ethereum || !account) { await connect(); throw new Error("Connect, then press the action again"); }
    setStatus(`${label} · confirm in wallet`); setTxHash(undefined);
    await switchNetwork(network);
    const wallet = createWalletClient({ account, chain: network === "base" ? baseSepolia : unichain, transport: custom(window.ethereum) });
    const hash = await (wallet.writeContract as unknown as (request: Record<string, unknown>) => Promise<`0x${string}`>)({ account, address, abi, functionName, args });
    setTxHash(hash); setStatus(`${label} · waiting for confirmation`);
    await clients[network].waitForTransactionReceipt({ hash });
    setStatus(`${label} confirmed`); await refresh();
  }

  const action = (label: string, task: () => Promise<void>) => async () => { try { await task(); } catch (error) { setStatus(error instanceof Error ? error.message : `${label} failed`); } };
  const marketSummary = useMemo(() => Object.values(markets).some((item) => item?.closed) ? "Closed onchain · claims enabled" : "Open · watching Unichain decision", [markets]);

  return <main>
    <nav><div className="mark">FLYNCH<span>.</span></div><div className="navActions"><span className="network"><i/> Reactive Omni live</span><button className="wallet" onClick={() => void connect()}>{account ? short(account) : "Connect wallet"}</button></div></nav>

    <section className="hero"><p className="eyebrow">Cross-chain market integrity</p><h1>One risk limit.<br/><em>Every chain.</em></h1><p className="lede">Trade firm RFQs and objective outcome markets while local caps enforce safety synchronously and Reactive Omni coordinates risk across Base and Unichain.</p><div className="actions"><button onClick={() => void refresh()}>Refresh live state</button><a href="#console">Open demo console</a></div></section>

    <section className="signal"><div><span>Origin</span><strong>Base or Unichain event</strong></div><b>→</b><div><span>Coordination</span><strong>Lasna Desk + Watchdog</strong></div><b>→</b><div><span>Enforcement</span><strong>Authenticated callbacks</strong></div></section>

    <section className="panel"><header><div><p className="eyebrow">Maker risk</p><h2>Global guardrail</h2></div><span className="live">{status}</span></header><div className="cards">{(["base", "unichain"] as const).map((key) => { const risk = risks[key], item = deployments[key], utilization = risk ? Math.min(100, Number(risk.used * 100n / (risk.allocated || 1n))) : 0; return <article key={key}><div className="cardtop"><h3>{item.name}</h3><span className={`pill s${risk?.state ?? 0}`}>{risk ? stateNames[risk.state] : "Loading"}</span></div><div className="metric"><strong>{risk ? compact(risk.used) : "—"}</strong><span> / {risk ? compact(risk.allocated) : "—"} kUSD used</span></div><div className="bar"><i style={{ width: `${utilization}%` }}/></div><dl><div><dt>Reserved</dt><dd>{risk ? `${compact(risk.reserved)} kUSD` : "—"}</dd></div><div><dt>Restricted max</dt><dd>{risk ? `${compact(risk.restrictedMaxFill)} kUSD` : "—"}</dd></div><div><dt>Epoch</dt><dd>{risk?.epoch.toString() ?? "—"}</dd></div><div><dt>State expiry</dt><dd>{risk?.stateExpiry ? new Date(Number(risk.stateExpiry) * 1000).toLocaleTimeString() : "—"}</dd></div></dl><a className="contract" href={`${item.explorer}/address/${item.quota}`}>Quota {short(item.quota)} ↗</a></article>; })}</div></section>

    <section className="marketPanel"><div className="sectionHead"><div><p className="eyebrow">Live outcome market</p><h2>Will the Unichain signal resolve YES?</h2></div><span className="marketStatus">{marketSummary}</span></div><div className="marketGrid">{(["base", "unichain"] as const).map((key) => { const market = markets[key], item = deployments[key]; return <article key={key}><span>{item.name}</span><strong>{market?.closed ? (market.outcome ? "YES" : "NO") : "OPEN"}</strong><div className="odds"><div><small>YES stake</small><b>{market ? compact(market.totalYes) : "—"} kUSD</b></div><div><small>NO stake</small><b>{market ? compact(market.totalNo) : "—"} kUSD</b></div></div><a href={`${item.explorer}/address/${item.market}`}>Market contract ↗</a></article>; })}</div><p className="marketId">Market ID <code>{liveMarketId}</code></p></section>

    <section className="console" id="console"><div className="sectionHead"><div><p className="eyebrow">Transaction console</p><h2>Use the deployed product</h2></div><div className="toggle"><button className={network === "base" ? "active" : ""} onClick={() => setNetwork("base")}>Base</button><button className={network === "unichain" ? "active" : ""} onClick={() => setNetwork("unichain")}>Unichain</button></div></div><div className="consoleGrid"><article><span className="step">01 · Demo funds</span><h3>Get kUSD and approve</h3><p>Mint test-only kUSD and authorize the deployed outcome market.</p><div className="buttonRow"><button onClick={action("Mint kUSD", () => runTx("Mint kUSD", selected.kusd, tokenAbi, "faucet"))}>Mint 1m kUSD</button><button onClick={action("Approve market", () => runTx("Approve market", selected.kusd, tokenAbi, "approve", [selected.market, 2n ** 256n - 1n]))}>Approve market</button></div></article><article><span className="step">02 · Trade outcome</span><h3>Place a live bet</h3><p>Stake kUSD on the mirrored market. Reactive closes both chains from one deciding event.</p><label>Amount kUSD<input value={amount} onChange={(event) => setAmount(event.target.value)}/></label><div className="buttonRow"><button onClick={action("YES bet", () => runTx("YES bet", selected.market, marketAbi, "bet", [liveMarketId, true, parseEther(amount)]))}>Bet YES</button><button className="secondary" onClick={action("NO bet", () => runTx("NO bet", selected.market, marketAbi, "bet", [liveMarketId, false, parseEther(amount)]))}>Bet NO</button><button className="secondary" onClick={action("Claim", () => runTx("Claim", selected.market, marketAbi, "claim", [liveMarketId]))}>Claim</button></div></article><article><span className="step">03 · Maker controls</span><h3>Register and reserve</h3><p>Register the connected maker, reserve firm-quote capacity, or cancel and release it.</p><label>Quote nonce<input value={nonce} onChange={(event) => setNonce(event.target.value)}/></label><label>Reserved notional kUSD<input value={amount} onChange={(event) => setAmount(event.target.value)}/></label><div className="buttonRow"><button onClick={action("Register maker", () => runTx("Register maker", selected.quoteBook, quoteBookAbi, "registerMaker", [[account ?? maker]]))}>Register</button><button onClick={action("Reserve quote", () => runTx("Reserve quote", selected.quoteBook, quoteBookAbi, "reserveQuote", [BigInt(nonce), parseEther(amount)]))}>Reserve</button><button className="secondary" onClick={action("Cancel quote", () => runTx("Cancel quote", selected.quoteBook, quoteBookAbi, "cancelQuote", [BigInt(nonce)]))}>Cancel</button></div></article></div>{txHash && <a className="txResult" href={`${selected.explorer}/tx/${txHash}`}>Confirmed transaction {short(txHash)} ↗</a>}</section>

    <section className="proof"><div><p className="eyebrow">Onchain race evidence</p><h2>55k fill. Two callbacks. One enforced cap.</h2></div><div className="timeline"><a href={`${deployments.base.explorer}/tx/${riskEvidence.fill}`}><i/>Base signed fill <code>{short(riskEvidence.fill)}</code></a><a href={`${deployments.base.explorer}/tx/${riskEvidence.baseAck}`}><i/>Base acknowledgement <code>{short(riskEvidence.baseAck)}</code></a><a href={`${deployments.unichain.explorer}/tx/${riskEvidence.unichainAck}`}><i/>Unichain acknowledgement <code>{short(riskEvidence.unichainAck)}</code></a><a href={`${deployments.base.explorer}/tx/${riskEvidence.priceMove}`}><i/>10% price trigger <code>{short(riskEvidence.priceMove)}</code></a></div></section>

    <footer><span>Built by deamybro for Reactive Omni · Every Second Counts</span><div><a href={`${deployments.reactive.explorer}/address/${deployments.reactive.desk}`}>Desk</a><a href={`${deployments.reactive.explorer}/address/${deployments.reactive.watchdog}`}>Watchdog</a><a href="https://github.com/deamybro/flynch">GitHub</a></div></footer>
  </main>;
}
