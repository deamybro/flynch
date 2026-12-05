import type { Metadata } from "next";
import "./globals.css";
export const metadata: Metadata = { title: "FLYNCH — Cross-chain market integrity", description: "Live Reactive Omni risk coordination across Base and Unichain." };
export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) { return <html lang="en"><body>{children}</body></html>; }
