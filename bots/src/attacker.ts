import { chains,fmt,maker,riskAbi } from "./common.js";
const r=await chains.uni.client.readContract({address:chains.uni.quota,abi:riskAbi,functionName:"riskOf",args:[maker]});const attempted=6_000n*10n**18n;console.log({maker,state:Number(r.state),attempted:`${fmt(attempted)} kUSD`,restrictedMax:`${fmt(r.restrictedMaxFill)} kUSD`,wouldReject:Number(r.state)===1&&attempted>r.restrictedMaxFill});
