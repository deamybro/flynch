# FLYNCH

FLYNCH is a cross-chain market-integrity layer for Base and Unichain. It combines local,
synchronous maker-risk caps with Reactive Omni coordination so that stale cross-chain fills can
be restricted and voided without making safety depend on callback speed.

Owner: [deamybro](https://github.com/deamybro)

## Current status

The repository is being built phase-by-phase. Phase 0 is complete: a live Base Sepolia event
triggered a Lasna Reactive execution and an authenticated Unichain Sepolia callback in 3 seconds.
Phase gates and live-chain evidence are recorded in [`docs/BUILD_LOG.md`](docs/BUILD_LOG.md), with
the compact transaction chain in [`docs/JUDGE.md`](docs/JUDGE.md).

## Build

```bash
forge install foundry-rs/forge-std@v1.11.0 \
  OpenZeppelin/openzeppelin-contracts@v5.5.0 \
  Reactive-Network/reactive-lib-omni@rev=3ade0dcf1d27e67e5783ef807e73a1b9e0c0cce8 \
  --no-git --shallow
forge build
forge test
```

Copy `.env.example` to `.env` only for local use. Never commit private keys.

The current deployment gate is documented in
[`docs/PHASE0_PROBE.md`](docs/PHASE0_PROBE.md).

