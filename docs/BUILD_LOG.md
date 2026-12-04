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


