# FLYNCH dashboard

Next.js dashboard for the live Base Sepolia, Unichain Sepolia, and Reactive Lasna deployment.

```bash
npm install
npm run build
npm run dev
```

The dashboard is read-only and uses public RPC endpoints. Contract addresses are public deployment
metadata in `lib/deployments.ts`; no private key is exposed to the browser.

