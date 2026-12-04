# Verified addresses

An address appears in the verified table only after `cast code` returns non-empty bytecode from the
named chain RPC. Verification time is recorded in Africa/Lagos time.

## Verified external contracts (2026-12-04 WAT)

`cast code` returned non-empty runtime bytecode for every row. `cast codehash` is included as a
compact reproducibility record.

| Component | Chain | Address | Runtime code hash |
|---|---|---|---|
| Reactive callback proxy | Base Sepolia | `0x476F44b11F5C942c58f4c8E3d0300E5710743585` | `0xe9180319ff981b2d5933544a0ae074e451a6e82a7e1da45c1452539e15338f52` |
| Reactive callback proxy | Unichain Sepolia | `0x775c9B990ADe401060B78D0e98684eEf8d2466C1` | `0xe9180319ff981b2d5933544a0ae074e451a6e82a7e1da45c1452539e15338f52` |
| Uniswap v4 PoolManager | Base Sepolia | `0x05E73354cFDd6745C338b50BcFDfA3Aa6fA03408` | `0x03c45db6d09b14da7c1f7239a5a49697f976d395277e6d2acb6fbed3f9e0249f` |
| Uniswap v4 StateView | Base Sepolia | `0x571291b572ed32ce6751a2cb2486ebee8defb9b4` | `0x0e54f1b36938b15a1d4207f9cfe5e13eee61c5393c7a498e859d5bdc86999c39` |
| Uniswap v4 Universal Router | Base Sepolia | `0x492e6456d9528771018deb9e87ef7750ef184104` | `0x952c879f642706a4d399eb917827b5a2a5519328446dba72aef3579909bf15ef` |
| Uniswap v4 PoolManager | Unichain Sepolia | `0x00b036b58a818b1bc34d502d3fe730db729e62ac` | `0x7c5e10e0bd8580e13b48751e4cd7db6315577488d0f76b20bc6c8bcbe2646dc0` |
| Uniswap v4 StateView | Unichain Sepolia | `0xc199f1072a74d4e905aba1a84d9a45e2546b6222` | `0x70c1b9c01b6793f9068a6ceda2a8767e1c92d2fd0d04c67a771bea3ac1587ddf` |
| Uniswap v4 Universal Router | Unichain Sepolia | `0xf70536b3bcc1bd1a972dc186a2cf84cc6da6be5d` | `0x87c34af74ff2c474c881845e3942b52b0de1f03a04196e1c1504bed3d7859e56` |

The Unichain PoolManager hash was queried at stable block `69500000`; the public RPC returned a
transient `no state found` error for its newest advertised block. Its separate `cast code` check at
latest succeeded and returned non-empty bytecode.

## Deployed FLYNCH contracts

None yet.

## Dependency sources

| Dependency | Pin used | Resolved commit |
|---|---|---|
| `reactive-lib-omni` | official repository HEAD on 2026-12-04 | `3ade0dcf1d27e67e5783ef807e73a1b9e0c0cce8` |
| OpenZeppelin Contracts | `v5.5.0` | `fcbae5394ae8ad52d8e580a3477db99814b9d565` |
| forge-std | `v1.11.0` | `8e40513d678f392f398620b3ef2b418648b33e89` |


