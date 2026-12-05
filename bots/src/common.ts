import { createPublicClient,defineChain,formatEther,http } from "viem";
import { baseSepolia } from "viem/chains";
export const maker="0x6478d2D4B2F21575555cc8930f36C7efcda407D7" as const;
const uni=defineChain({id:1301,name:"Unichain Sepolia",nativeCurrency:{name:"Ether",symbol:"ETH",decimals:18},rpcUrls:{default:{http:["https://sepolia.unichain.org"]}}});
export const chains={base:{quota:"0x0692A5FF851C1D41454e42e5C7C23f6A92770d2a" as const,client:createPublicClient({chain:baseSepolia,transport:http("https://sepolia.base.org")})},uni:{quota:"0x344Fe94950d4882D1441EA22f78833D8aDf26aFf" as const,client:createPublicClient({chain:uni,transport:http()})}};
export const riskAbi=[{type:"function",name:"riskOf",stateMutability:"view",inputs:[{name:"maker",type:"address"}],outputs:[{name:"risk",type:"tuple",components:[{name:"allocated",type:"uint256"},{name:"used",type:"uint256"},{name:"reserved",type:"uint256"},{name:"netBase",type:"int256"},{name:"state",type:"uint8"},{name:"stateExpiry",type:"uint64"},{name:"epoch",type:"uint64"},{name:"restrictedMaxFill",type:"uint256"},{name:"voidAfterTime",type:"uint64"},{name:"voidThreshold",type:"uint256"}]}]}] as const;
export const fmt=(n:bigint)=>Number(formatEther(n)).toLocaleString();
