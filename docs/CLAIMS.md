# Claims ledger

Claims are promoted only when the cited test or live receipts establish them.

| Claim | Evidence | Status |
|---|---|---|
| A local fill above a maker's chain allocation reverts without Reactive | `testLocalCapRejectsFillWithoutReactive` | PROVEN LOCALLY |
| A cross-chain breach restricts both destination chains | Live transaction chain (pending) | UNPROVEN |
| A post-trigger fill is voided and refunded | Foundry + live scenario (pending) | UNPROVEN |
| The probe requests an authenticated Omni V1 callback with 500k gas | `testSubscribesAndRequestsAuthenticatedOmniCallback` | PROVEN LOCALLY |
| Base → Lasna → Unichain callback works live | Origin `0x18bebc…2fd9e`, reaction `0xb0db59…021e8`, callback `0x1233b6…dde47`; receiver state matches | PROVEN LIVE |


