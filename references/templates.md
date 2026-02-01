# Official Solana Foundation Templates

Source: https://github.com/solana-foundation/templates
Browse: https://solana.com/developers/templates

## Usage

```bash
# Interactive
npx create-solana-dapp@latest

# Direct template
npx create-solana-dapp@latest -t solana-foundation/templates/<path>
```

## Kit Templates (@solana/kit — Recommended for New Projects)

### nextjs
`-t solana-foundation/templates/kit/nextjs`
Next.js + Tailwind + @solana/react-hooks. Basic frontend starter with wallet connection.

### nextjs-anchor
`-t solana-foundation/templates/kit/nextjs-anchor`
Next.js + Anchor vault program. Full-stack starter with Codama-generated type-safe client.
- Stack: Next.js 16, React 19, Tailwind v4, Anchor (Rust)
- Includes: SOL vault program, deposit/withdraw UI, Codama client generation
- Testing: LiteSVM (fast lightweight Solana VM)
- Best for: Learning Anchor, building full-stack dApps

### react-vite
`-t solana-foundation/templates/kit/react-vite`
React + Vite + Tailwind + @solana/react-hooks. Lightweight alternative to Next.js.

### react-vite-anchor
`-t solana-foundation/templates/kit/react-vite-anchor`
React Vite + Anchor vault program. Same as nextjs-anchor but with Vite instead of Next.js.

## Mobile Templates

### kit-expo-minimal
`-t solana-foundation/templates/mobile/kit-expo-minimal`
Minimal Expo + React Native + Solana Kit. Best starting point for mobile.

### web3js-expo
`-t solana-foundation/templates/mobile/web3js-expo`
Expo + React Native + @solana/web3.js. Mobile starter with legacy SDK.

### web3js-expo-paper
`-t solana-foundation/templates/mobile/web3js-expo-paper`
Same as above + React Native Paper UI components.

## Web3.js Templates (Legacy — Use Kit for New Projects)

### web3js-next-tailwind
`-t solana-foundation/templates/web3js/web3js-next-tailwind`
Next.js + @solana/web3.js + Wallet Adapter. Legacy frontend starter.

### web3js-next-tailwind-basic
`-t solana-foundation/templates/web3js/web3js-next-tailwind-basic`
Same + basic Anchor program.

### web3js-next-tailwind-counter
`-t solana-foundation/templates/web3js/web3js-next-tailwind-counter`
Same + Anchor counter program. Good for learning Anchor basics.

### web3js-react-vite-tailwind
`-t solana-foundation/templates/web3js/web3js-react-vite-tailwind`
React Vite + @solana/web3.js + Wallet Adapter.

### web3js-react-vite-tailwind-basic / counter
Same patterns with Vite instead of Next.js.

## Community Templates

### drift-hello-world
`-t solana-foundation/templates/community/drift-hello-world`
Next.js + Drift Protocol integration. Shows basic perps/DeFi setup.

### merkle-airdrop
`-t solana-foundation/templates/community/merkle-airdrop`
Efficient SOL airdrop via Merkle tree. Script-driven, handles many recipients.

### phantom-embedded-js / react / react-native
Phantom embedded wallet integration (no browser extension needed).
- `phantom-embedded-js` — Vanilla JS + Vite
- `phantom-embedded-react` — Next.js
- `phantom-embedded-react-native-starter` — Expo

### lazorkit-starter-next / vite / expo
LazorKit passkey wallet integration (biometric auth, no seed phrases).

### supabase-auth
`-t solana-foundation/templates/community/supabase-auth`
Authenticate Solana wallets with Supabase. Good for apps needing user accounts.

### x402-template
`-t solana-foundation/templates/community/x402-template`
X402 payment protocol integration. Micropayments for API access.

### solana-chatgpt-kit
`-t solana-foundation/templates/community/solana-chatgpt-kit`
ChatGPT app with Solana features — swaps, transfers, staking via natural language.

### zk-compression-airdrop
`-t solana-foundation/templates/community/zk-compression-airdrop`
ZK Compression-based airdrop. Much cheaper than regular airdrops.

### commerce-kit-store
`-t solana-foundation/templates/community/commerce-kit-store`
E-commerce store template with Solana Pay integration.

## Pinocchio Templates

### pinocchio-counter
`-t solana-foundation/templates/pinocchio/pinocchio-counter`
Native Solana program using Pinocchio (no Anchor). Minimal, high-performance.

## Choosing a Template

| Building... | Use This Template |
|-------------|-------------------|
| First Solana project | `kit/nextjs-anchor` |
| Frontend only (no program) | `kit/nextjs` or `kit/react-vite` |
| Full-stack dApp | `kit/nextjs-anchor` or `kit/react-vite-anchor` |
| Mobile app | `mobile/kit-expo-minimal` |
| DeFi / perps | `community/drift-hello-world` |
| Token airdrop | `community/merkle-airdrop` or `community/zk-compression-airdrop` |
| Embedded wallets (no extension) | `community/phantom-embedded-react` |
| Passkey auth | `community/lazorkit-starter-next` |
| E-commerce | `community/commerce-kit-store` |
| API with payments | `community/x402-template` |
| Native program (no Anchor) | `pinocchio/pinocchio-counter` |
| AI + Solana | `community/solana-chatgpt-kit` |

## Codama Client Generation

The `nextjs-anchor` and `react-vite-anchor` templates use Codama to generate type-safe TypeScript clients from Anchor IDLs:

```bash
npm run setup          # Build program + generate client
npm run codama:js      # Regenerate client only
```

This is the modern approach — generates clients using `@solana/kit` instead of the legacy `@coral-xyz/anchor` client.
