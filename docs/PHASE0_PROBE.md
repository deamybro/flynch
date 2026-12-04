# Phase 0 Reactive Omni probe

The gate is a real Base Sepolia `Ping` event that causes `ProbeReactive` on Lasna to request a
500,000-gas V1 callback to `ProbeReceiver` on Unichain Sepolia. The receiver accepts calls only from
the verified Unichain callback proxy and only when the injected sender is the deployed reactive
contract.

## Secrets and prerequisites

Copy `.env.example` to `.env` and fill the three private-key variables locally. Never paste, print,
or commit those values. The accounts need Base Sepolia ETH, Unichain Sepolia ETH, and lREACT on
Lasna. The `.env` file is ignored by Git.

The receiver and reactive contract have immutable references to each other. Before either is
deployed, calculate their next CREATE addresses from the relevant broadcaster address and current
nonce. Put those two predicted addresses into `PROBE_RECEIVER_ADDRESS` and
`PROBE_REACTIVE_ADDRESS`. Abort if either account sends another transaction before deployment.

## Deployment commands

```bash
forge script contracts/script/DeployProbeEmitter.s.sol:DeployProbeEmitter \
  --rpc-url base_sepolia --broadcast

forge script contracts/script/DeployProbeReceiver.s.sol:DeployProbeReceiver \
  --rpc-url unichain_sepolia --broadcast

forge script contracts/script/DeployProbeReactive.s.sol:DeployProbeReactive \
  --rpc-url lasna --broadcast --gas-limit 3000000 --gas-price 112000000000

forge script contracts/script/SendProbe.s.sol:SendProbe \
  --rpc-url base_sepolia --broadcast
```

Record the origin, Lasna reaction, and Unichain callback transaction hashes in `BUILD_LOG.md` only
after verifying their receipts and contract state. The successful run is recorded in
`BUILD_LOG.md` and `JUDGE.md`.

