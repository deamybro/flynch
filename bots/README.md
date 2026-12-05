# Demo bots

The TypeScript bots use `viem` and the public deployment map. They are read-only by default.

- `npm run maker` prints the maker's quota state on both chains.
- `npm run attacker` checks whether a 6k fill is above the live restricted cap.
- `npm run late-bettor` monitors recent market-close events.

