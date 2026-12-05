# Claims ledger

Claims are promoted only when the cited test or live receipts establish them.

| Claim | Evidence | Status |
|---|---|---|
| A local fill above a maker's chain allocation reverts without Reactive | `testLocalCapRejectsFillWithoutReactive` | PROVEN LOCALLY |
| A cross-chain breach sends state callbacks to both destination chains | Fill `0x2e98cc…d0271`; Base ack `0x831462…39f4`; Unichain ack `0xf4596f…07b0` | PROVEN LIVE |
| A 10% Base price move restricts Unichain to a 5k fill cap | Price move `0xf62053…6575`; live epoch 3 state; 6k `eth_call` reverted with selector `0x3a0d2526` | PROVEN LIVE |
| A post-trigger fill is voided and refunded | `testPostTriggerFillCanBeVoidedAndRefunded` | PROVEN LOCALLY; LIVE PENDING |
| The probe requests an authenticated Omni V1 callback with 500k gas | `testSubscribesAndRequestsAuthenticatedOmniCallback` | PROVEN LOCALLY |
| Base → Lasna → Unichain callback works live | Origin `0x18bebc…2fd9e`, reaction `0xb0db59…021e8`, callback `0x1233b6…dde47`; receiver state matches | PROVEN LIVE |
| Idle Desk and Watchdog do not subscribe to Cron10 | Dynamic-subscription unit tests plus Lasna registry inspection | PROVEN LOCALLY + VERIFIED LIVE |
| Mirrored outcome markets settle after their deadline and pay claims on both chains | Base settle `0xe4f2a8…6d7e0` + claim `0x201856…9d90a`; Unichain settle `0x407f86…8bffa` + claim `0x822fd0…9d83d` | PROVEN LIVE (DEADLINE FALLBACK) |
| A Reactive decision closes both mirrored markets and refunds a post-event bet | Local tests cover classification; the live decision callback did not arrive before the deadline | PROVEN LOCALLY; LIVE PENDING |


