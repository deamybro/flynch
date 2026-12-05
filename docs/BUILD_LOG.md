# Build log

## 2026-12-04 — Ownership and Phase 0 start

- Project owner normalized to GitHub user `deamybro`.
- Removed the stale third-party attribution from the supplied planning text.
- Began Phase 0 locally. No deployment, transaction hash, or live-loop claim has been made.
- Dependency source and testnet address verification remain required before the Phase 0 gate can pass.

## 2026-12-04 — Phase 0 verification and first P0 slice

- Installed `reactive-lib-omni`, OpenZeppelin Contracts `v5.5.0`, and forge-std `v1.11.0`.
- Read `AbstractReactive`, `AbstractCallback`, `AbstractPayer`, `IReactive`,
  `ISystemContract`, and `ISubscriptionService` before using the Omni interfaces.
- Verified non-empty bytecode for all eight supplied callback-proxy and Uniswap v4 addresses.
- Implemented demo tokens, signed EIP-712 RFQ fills, five-second settlement escrow, synchronous
  local quota enforcement, graded maker states with local expiry, and callback control sequencing.
- Latest complete local run: 8 tests passed, 0 failed, 0 skipped; contract sizes are below EVM limits.
- Added reentrancy protection around escrow token transfers and bounded the base-size signed cast.
- Phase 0 is not complete: a live Base → Lasna → Unichain probe and callback-gas probe remain.

## 2026-12-04 — Phase 0 probe prepared

- Added `ProbeEmitter`, `ProbeReactive`, and `ProbeReceiver` for the live Base Sepolia → Lasna →
  Unichain Sepolia gate.
- The reactive contract uses `requestCallbackV_1_0` with the required zero-address placeholder and a
  200,000 gas callback request.
- Added authenticated callback simulation with a mock system contract etched at the library's
  canonical `SYSTEM` address.
- Added separate deployment and send scripts plus `docs/PHASE0_PROBE.md`.
- Latest local run: 10 tests passed, 0 failed, 0 skipped.
- Live status remains UNPROVEN because `.env` and funded testnet deployment accounts are absent.

## 2026-12-04 — Phase 0 live gate passed

- Deployed `ProbeEmitter` to Base Sepolia at
  `0x6A897dbB6FFE327B3B7E0Db87b1212f563d844Ef`.
- The first live callback used a 200,000 gas request. Lasna produced the reaction, but the
  Unichain proxy emitted `CallbackFailure`; direct estimation showed the receiver method alone
  needed 114,335 gas before proxy accounting overhead.
- Raised the callback request to 500,000 gas and redeployed the nonce-matched receiver/reactive
  pair at `0xcc3f5427dCc4aEE429F6A75A9a61941C5F8C5696`.
- Verified non-empty code, an active Lasna subscription, 0.1 lREACT reactive reserves, 0.0005
  Unichain ETH callback reserves, and zero debt before the second probe.
- The second probe completed Base Sepolia → Lasna → Unichain Sepolia:
  - Base origin: `0x18bebcf7fb4a13dcc6264bdafe7439ea1ba3c348f91e314f1f29fd5ee7c2fd9e`
  - Lasna reaction: `0xb0db59db0da947c4d450e6a625e17775ae2f44833a7f7aaf3031efcadde021e8`
  - Unichain callback: `0x1233b6211549a40a3b9a9f55ad2919b8dbfbab6b7640da039e12c207137dde47`
- `ProbeReceiver` recorded ping ID
  `0x8cd75099ff3a85b5147e0ef1fd9657a9ed682b34424f075e03af88f6d44dc8d0`,
  origin chain `84532`, origin timestamp `1796404375`, and callback timestamp `1796404378`.
  Observed origin-to-callback latency was 3 seconds.
- Latest local run after the gas-limit correction: 10 tests passed.
- Phase 0 is complete. Product-level breach restriction and refund claims remain gated on later
  live scenarios.

## 2026-12-05 — P0/P1 deployment and live risk proof

- Added reservation-aware quotas, voidable five-second fill escrow, global six-bucket aggregation,
  ordered dual-chain state callbacks, watchdog retries, safe revoke-before-grant rebalancing, binary
  event markets, price-move restrictions, and deterministic reference events.
- Detected and fixed idle Cron10 reserve drain before accepting the deployment. The final Desk and
  Watchdog subscribe dynamically only while work is pending; the earlier pair is superseded.
- Deployed the final stacks to Base Sepolia, Unichain Sepolia, and Reactive Lasna. Both destination
  controls point to watchdog `0x87225B02CEB9a6152bD258af52b6b90E6A45058C`.
- Funded the final Desk and Watchdog with 0.1 lREACT each and both controls with 0.0005 test ETH.
  The system and callback-proxy debt checks all returned zero.
- Live fill `0x2e98cc46c79b40293d4b8188f99fd4748caebae9340789f65efe710a433d0271`
  raised Base exposure to 55k and caused command
  `0xfbc8866290afd7313403deb580ab0153696c68160789f0e62e7fadc9bad3fa26`.
- Base acknowledged in `0x831462effd66dd117291aea9943b6d4c380aee97a79685001b781dbab47239f4`;
  Unichain acknowledged in
  `0xf4596ffa84ca4b9348aee0caa5b69a3ab6c1e3b8bfc4558c21f01865612407b0`.
- Base price move `0xf62053705baafc94f6fe76d9c1923f4e63e6831f1de264e0792af8ac9b446575`
  advanced Unichain to epoch 3, state `Restricted`, with a 5k maximum. A correctly signed 6k fill
  simulation reverted with `RestrictedFillTooLarge` (`0x3a0d2526`).
- Added a production-building Next.js dashboard, TypeScript maker/attacker/late-bettor bots, and a
  reproducible 60-runs-per-variant simulation benchmark. The benchmark is not labelled as live.
- Verification: `forge test -q`, dashboard `next build`, and bot `tsc --noEmit` all pass.
- Deployed the dashboard to Vercel production at
  `https://web-three-ochre-45.vercel.app` and verified an anonymous HTTP 200 response containing
  the expected FLYNCH page title.

## 2026-12-05 — Product console and live-market recovery

- Replaced the read-only dashboard with an interactive console for wallet connection, demo kUSD
  faucet and approval, mirrored-market betting and claims, maker registration, and quote
  reservation/cancellation. Live risk and market reads remain sourced from the deployed contracts.
- Added a reproducible `bots/src/live-market.ts` runner that creates the same market on Base and
  Unichain, waits for Reactive tracking, places honest bets, emits the deciding event, races a late
  bet, verifies both close callbacks and the refund, and writes transaction evidence only after all
  checks pass.
- The first market attempt exposed an operational failure: the Desk had `0.011493 lREACT` debt and
  was inactive. Funding through Omni `depositTo(address)` cleared the debt; direct contract balance
  alone had not done so. The Watchdog was also topped up through `depositTo`.
- A later tracked market proved that dynamic market creation reached the Desk, but the decision
  close is still pending live verification. No close/refund claim has been promoted to `CLAIMS.md`.
- Verification after the UI expansion: `forge test -q`, bot `tsc --noEmit`, dashboard typecheck,
  and production `next build` pass.

## 2026-12-05 — Outcome-market deadline settlement

- The tracked mirrored market remained open after its shared deadline; the earlier decision event
  did not produce observable close callbacks before expiry.
- Executed the permissionless `settleNoAfterDeadline` liveness path on Base Sepolia and Unichain
  Sepolia. Both contracts closed with outcome NO and the exact shared deadline as `eventTime`.
- Successfully claimed 200 kUSD on Base through the no-winner refund branch and 100 kUSD on
  Unichain as the winning NO stake.
- Added `evidence/live-market.json` with the four successful live transaction hashes. The live
  evidence is explicitly labelled as deadline fallback; Reactive decision close remains pending.


