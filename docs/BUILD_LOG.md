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


