# Judge evidence

## Phase 0 — Reactive Omni live proof

The live probe passed on 2026-12-04.

| Step | Chain | Transaction |
|---|---|---|
| Emit `Ping` | Base Sepolia (84532) | `0x18bebcf7fb4a13dcc6264bdafe7439ea1ba3c348f91e314f1f29fd5ee7c2fd9e` |
| Reactive execution and V1 callback request | Lasna (5318007) | `0xb0db59db0da947c4d450e6a625e17775ae2f44833a7f7aaf3031efcadde021e8` |
| Authenticated callback | Unichain Sepolia (1301) | `0x1233b6211549a40a3b9a9f55ad2919b8dbfbab6b7640da039e12c207137dde47` |

The destination contract stored the exact ping ID, origin chain ID 84532, origin timestamp
1796404375, and callback timestamp 1796404378. The measured end-to-end onchain timestamp delta is
3 seconds. The callback entered through the verified Unichain proxy
`0x775c9B990ADe401060B78D0e98684eEf8d2466C1` and the receiver authenticated the injected reactive
sender `0xcc3f5427dCc4aEE429F6A75A9a61941C5F8C5696`.

The first 200,000-gas attempt is retained as negative evidence: Unichain transaction
`0x8a116c530c3e6ff65cd126b2f11f68818ae700c5388ba6ff91f46f9acaa3080e` emitted
`CallbackFailure`. Raising the request to 500,000 gas produced the successful transaction above.

