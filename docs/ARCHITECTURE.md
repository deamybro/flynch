# Architecture

FLYNCH separates synchronous local safety from asynchronous cross-chain coordination.

1. `FlynchQuoteBook` authenticates and escrows RFQ fills.
2. `FlynchQuota` enforces each chain's allocated slice in the fill transaction.
3. `FlynchControl` accepts ordered Reactive callbacks and forwards state changes locally.
4. `FlynchDesk` mirrors events from both chains and coordinates global rolling-window limits.

The local allocation remains authoritative if Reactive delivery is late or unavailable.

