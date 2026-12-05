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

## P0/P1 — live global risk enforcement

| Step | Chain | Evidence |
|---|---|---|
| Signed 55k RFQ fill | Base Sepolia | `0x2e98cc46c79b40293d4b8188f99fd4748caebae9340789f65efe710a433d0271` |
| State command acknowledged | Base Sepolia | `0x831462effd66dd117291aea9943b6d4c380aee97a79685001b781dbab47239f4` |
| Same command acknowledged | Unichain Sepolia | `0xf4596ffa84ca4b9348aee0caa5b69a3ab6c1e3b8bfc4558c21f01865612407b0` |
| 10% reference price move | Base Sepolia | `0xf62053705baafc94f6fe76d9c1923f4e63e6831f1de264e0792af8ac9b446575` |

The two acknowledgements share command ID
`0xfbc8866290afd7313403deb580ab0153696c68160789f0e62e7fadc9bad3fa26`.
After the price event, the Unichain quota returned epoch 3, state `Restricted`, expiry
`1796450143`, and restricted maximum `5000000000000000000000` (5k kUSD). A correctly signed 6k
fill simulation reverted with selector `0x3a0d2526`, exactly
`RestrictedFillTooLarge(uint256,uint256)`.

Dashboard: `https://web-three-ochre-45.vercel.app`

## Live mirrored outcome-market settlement

Market `0xecdbb95a3bd064161974431062a18ea7d0690090c037803c4149172c48d07ab1`
was created and funded on Base Sepolia and Unichain Sepolia with a shared deadline. The live
Reactive decision close was not observed before that deadline, so the permissionless liveness
fallback settled both copies to NO using the deadline as the event time.

| Step | Chain | Transaction | Result |
|---|---|---|---|
| Deadline settlement | Base Sepolia | `0xe4f2a88a397238f5e178a0c5fec38f0152a63a9297c5d7c31648b2625506d7e0` | Closed NO; 200 kUSD YES / 0 NO |
| Claim | Base Sepolia | `0x20185654f627b02bbb5ae82d8c4915c323a2cbb48ea38f9594d51ba031c9d90a` | 200 kUSD returned by the no-winner rule |
| Deadline settlement | Unichain Sepolia | `0x407f864a9d6eb316324a699dd9b79e93faefd888d0ca1b9c52a0f8fbe0f8bffa` | Closed NO; 0 YES / 100 kUSD NO |
| Claim | Unichain Sepolia | `0x822fd088bd2114de62bc08750651063d070e90bbec6762b6011c6449b529d83d` | 100 kUSD paid |

This proves live mirrored deadline settlement and claims. It does **not** promote the Reactive
decision-close or post-event-refund path to live-proven status; those remain locally proven.

