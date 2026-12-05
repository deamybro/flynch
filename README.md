# FLYNCH

FLYNCH is a cross-chain market-integrity layer for Base and Unichain. It combines local,
synchronous maker-risk caps with Reactive Omni coordination so that stale cross-chain fills can
be restricted and voided without making safety depend on callback speed.

Owner: [deamybro](https://github.com/deamybro)

Live dashboard: [web-three-ochre-45.vercel.app](https://web-three-ochre-45.vercel.app)

## Current status

P0 and P1 are implemented and deployed. A live 55k Base fill crossed the Desk's 50k rolling
limit, produced authenticated callbacks on Base and Unichain, and advanced both local quota epochs.
A separate 10% Base price move restricted Unichain to 5k; a correctly signed 6k fill then reverted
with `RestrictedFillTooLarge`. Phase gates and transaction evidence are recorded in
[`docs/BUILD_LOG.md`](docs/BUILD_LOG.md) and [`docs/JUDGE.md`](docs/JUDGE.md).

The repo also contains a live-state Next.js dashboard, three read-only demo bots, and a labelled
120-row simulation benchmark. P2 markout scoring remains intentionally out of scope until approved.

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

Run the live-state dashboard with `cd web && npm install && npm run dev`.

