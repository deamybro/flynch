# Architecture

FLYNCH separates synchronous local safety from asynchronous cross-chain coordination.

1. `FlynchQuoteBook` authenticates and escrows RFQ fills.
2. `FlynchQuota` enforces each chain's allocated slice in the fill transaction.
3. `FlynchControl` accepts ordered Reactive callbacks and forwards state changes locally.
4. `FlynchDesk` mirrors events from both chains and coordinates global rolling-window limits.
5. `FlynchWatchdog` retries unacknowledged state commands with bounded gas escalation.
6. `FlynchMarket` settles binary event markets on authenticated Reactive callbacks and provides a
   permissionless no-event deadline fallback.
7. `FlynchReferencePool` is an explicitly labelled deterministic fallback event source for the demo.

The local allocation remains authoritative if Reactive delivery is late or unavailable.

Cron10 subscriptions are dynamic: the Desk subscribes only while markets are active, and the
Watchdog only while commands are awaiting acknowledgements. This prevents idle reserve drain.

