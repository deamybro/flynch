export const maker = "0x6478d2D4B2F21575555cc8930f36C7efcda407D7" as const;
export const liveMarketId = "0xecdbb95a3bd064161974431062a18ea7d0690090c037803c4149172c48d07ab1" as const;

export const deployments = {
  base: { id: 84532, hexId: "0x14a34", name: "Base Sepolia", rpc: "https://sepolia.base.org", explorer: "https://sepolia.basescan.org", quota: "0x0692A5FF851C1D41454e42e5C7C23f6A92770d2a" as const, quoteBook: "0x344Fe94950d4882D1441EA22f78833D8aDf26aFf" as const, market: "0x47d985839CD603362C0bbe149eBA3497B30D7355" as const, control: "0x8608AD336984FA34f010680349dcEe5FEa90e238" as const, reference: "0x16c068BdE9ee3F4F6A0268f4B9939D1e1086Fa80" as const, keth: "0xC1790ef3C2a30af236a0050813f5e2f9eF062bB2" as const, kusd: "0x720f8f7602A9eCef4B230b6658BA9896A958b53B" as const },
  unichain: { id: 1301, hexId: "0x515", name: "Unichain Sepolia", rpc: "https://sepolia.unichain.org", explorer: "https://sepolia.uniscan.xyz", quota: "0x344Fe94950d4882D1441EA22f78833D8aDf26aFf" as const, quoteBook: "0x47d985839CD603362C0bbe149eBA3497B30D7355" as const, market: "0x8608AD336984FA34f010680349dcEe5FEa90e238" as const, control: "0x16c068BdE9ee3F4F6A0268f4B9939D1e1086Fa80" as const, reference: "0xFB4Ac0Cb9Eef85b1732e2e8a6a5f7bc316755717" as const, keth: "0x720f8f7602A9eCef4B230b6658BA9896A958b53B" as const, kusd: "0x0692A5FF851C1D41454e42e5C7C23f6A92770d2a" as const },
  reactive: { name: "Reactive Lasna", explorer: "https://lasna.reactscan.net", desk: "0xebD4831E143907339F34c43cDD5f752Ac2779b98" as const, watchdog: "0x87225B02CEB9a6152bD258af52b6b90E6A45058C" as const },
} as const;

export const riskAbi = [{ type: "function", name: "riskOf", stateMutability: "view", inputs: [{ name: "maker", type: "address" }], outputs: [{ name: "risk", type: "tuple", components: [{ name: "allocated", type: "uint256" }, { name: "used", type: "uint256" }, { name: "reserved", type: "uint256" }, { name: "netBase", type: "int256" }, { name: "state", type: "uint8" }, { name: "stateExpiry", type: "uint64" }, { name: "epoch", type: "uint64" }, { name: "restrictedMaxFill", type: "uint256" }, { name: "voidAfterTime", type: "uint64" }, { name: "voidThreshold", type: "uint256" }] }] }] as const;
export const tokenAbi = [
  { type: "function", name: "faucet", stateMutability: "nonpayable", inputs: [], outputs: [] },
  { type: "function", name: "approve", stateMutability: "nonpayable", inputs: [{ name: "spender", type: "address" }, { name: "amount", type: "uint256" }], outputs: [{ name: "", type: "bool" }] },
  { type: "function", name: "balanceOf", stateMutability: "view", inputs: [{ name: "account", type: "address" }], outputs: [{ name: "", type: "uint256" }] },
] as const;
export const marketAbi = [
  { type: "function", name: "bet", stateMutability: "nonpayable", inputs: [{ name: "marketId", type: "bytes32" }, { name: "yes", type: "bool" }, { name: "amount", type: "uint128" }], outputs: [] },
  { type: "function", name: "claim", stateMutability: "nonpayable", inputs: [{ name: "marketId", type: "bytes32" }], outputs: [{ name: "payout", type: "uint256" }] },
  { type: "function", name: "settleNoAfterDeadline", stateMutability: "nonpayable", inputs: [{ name: "marketId", type: "bytes32" }], outputs: [] },
  { type: "function", name: "lateRefund", stateMutability: "view", inputs: [{ name: "marketId", type: "bytes32" }, { name: "bettor", type: "address" }], outputs: [{ name: "", type: "uint256" }] },
  { type: "function", name: "markets", stateMutability: "view", inputs: [{ name: "marketId", type: "bytes32" }], outputs: [{ name: "watchChainId", type: "uint256" }, { name: "watchContract", type: "address" }, { name: "topic0", type: "uint256" }, { name: "conditionHash", type: "bytes32" }, { name: "deadline", type: "uint64" }, { name: "eventTime", type: "uint64" }, { name: "closed", type: "bool" }, { name: "outcome", type: "bool" }, { name: "totalYes", type: "uint256" }, { name: "totalNo", type: "uint256" }, { name: "validYes", type: "uint256" }, { name: "validNo", type: "uint256" }] },
] as const;
export const quoteBookAbi = [
  { type: "function", name: "registerMaker", stateMutability: "nonpayable", inputs: [{ name: "wallets", type: "address[]" }], outputs: [] },
  { type: "function", name: "reserveQuote", stateMutability: "nonpayable", inputs: [{ name: "nonce", type: "uint256" }, { name: "notional", type: "uint256" }], outputs: [] },
  { type: "function", name: "cancelQuote", stateMutability: "nonpayable", inputs: [{ name: "nonce", type: "uint256" }], outputs: [] },
] as const;
export const riskEvidence = {
  fill: "0x2e98cc46c79b40293d4b8188f99fd4748caebae9340789f65efe710a433d0271",
  baseAck: "0x831462effd66dd117291aea9943b6d4c380aee97a79685001b781dbab47239f4",
  unichainAck: "0xf4596ffa84ca4b9348aee0caa5b69a3ab6c1e3b8bfc4558c21f01865612407b0",
  priceMove: "0xf62053705baafc94f6fe76d9c1923f4e63e6831f1de264e0792af8ac9b446575",
} as const;
