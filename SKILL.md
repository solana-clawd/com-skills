---
name: solana-developer
description: The definitive Solana development skill for AI agents. Use when building Solana programs (Anchor or native Rust), creating dApps with wallet integration, working with SPL tokens and Token Extensions, NFTs (Metaplex/compressed), DeFi primitives (AMMs, lending, vaults), Solana Actions/Blinks, or deploying to devnet/mainnet. Covers the full Solana development lifecycle from scaffolding to deployment, including common errors and ecosystem integrations (Jupiter, Helius, Jito, DAS API).
---

# Solana Developer

Full Solana development lifecycle for AI agents: scaffold → build → test → deploy.

## Quick Start

Scaffold a full-stack dApp with `create-solana-dapp` (official Solana Foundation templates):

```bash
# Interactive mode — pick a template
npx create-solana-dapp@latest

# Recommended: Next.js + Anchor program + @solana/kit
npx create-solana-dapp@latest -t solana-foundation/templates/kit/nextjs-anchor

# Frontend only (no on-chain program)
npx create-solana-dapp@latest -t solana-foundation/templates/kit/nextjs

# React SPA + Anchor
npx create-solana-dapp@latest -t solana-foundation/templates/kit/react-vite-anchor
```

Scaffold an Anchor program only (no frontend):
```bash
anchor init my-program
```

Scaffold a native Rust program:
```bash
bash scripts/scaffold-native.sh my-program
```

Get devnet SOL:
```bash
bash scripts/airdrop.sh
```

Deploy:
```bash
bash scripts/deploy.sh devnet
```

Full template catalog → [references/templates.md](references/templates.md)

## Choose Your Stack

### Client Library

| Library | When to use |
|---------|-------------|
| **@solana/kit** (new, recommended) | All new projects. Modern, tree-shakeable, type-safe |
| **@solana/web3.js** (legacy) | Existing projects, wider ecosystem examples |

### Program Framework

| Framework | When to use | Reference |
|-----------|-------------|-----------|
| **Anchor** | Most projects. Handles boilerplate, validation, serialization | [references/anchor.md](references/anchor.md) |
| **Native Rust** | Max control, minimal dependencies, learning internals | [references/native-programs.md](references/native-programs.md) |

### Frontend Template

| Template | Command |
|----------|---------|
| **Next.js + Kit + Anchor** (recommended) | `npx create-solana-dapp@latest -t solana-foundation/templates/kit/nextjs-anchor` |
| **React Vite + Kit + Anchor** | `npx create-solana-dapp@latest -t solana-foundation/templates/kit/react-vite-anchor` |
| **Next.js + Kit** (no program) | `npx create-solana-dapp@latest -t solana-foundation/templates/kit/nextjs` |
| **Mobile (Expo + Kit)** | `npx create-solana-dapp@latest -t solana-foundation/templates/kit-expo-minimal` |

All templates → [references/templates.md](references/templates.md)

## Core Concepts

### Account Model

Everything on Solana is an account. Programs are stateless — they read/write to accounts passed in.

```
Account {
  lamports: u64,        // Balance (1 SOL = 1_000_000_000 lamports)
  data: Vec<u8>,        // Arbitrary data (program state)
  owner: Pubkey,        // Program that owns this account
  executable: bool,     // Is this a program?
  rent_epoch: u64,      // When rent was last collected
}
```

**Key rules:**
- Only the owner program can modify `data` and debit `lamports`
- Anyone can credit lamports to any account
- Accounts must be rent-exempt (≈ `data.len() * 6.96 + 890_880` lamports)

### Program Derived Addresses (PDAs)

Deterministic addresses derived from seeds + program ID. No private key exists.

```rust
let (pda, bump) = Pubkey::find_program_address(
    &[b"vault", user.key().as_ref()],
    &program_id,
);
```

PDAs let programs sign for accounts via `invoke_signed`. Always store the bump seed.

### Cross-Program Invocations (CPIs)

```rust
// CPI to System Program (transfer SOL)
invoke(
    &system_instruction::transfer(&from.key(), &to.key(), amount),
    &[from.clone(), to.clone(), system_program.clone()],
)?;

// CPI with PDA signer
invoke_signed(
    &instruction,
    &accounts,
    &[&[b"vault", user.as_ref(), &[bump]]],
)?;
```

### Compute Budget

- Default: 200,000 CU per instruction, max 1,400,000 CU per tx
- Priority fees: `ComputeBudgetInstruction::set_compute_unit_price(micro_lamports)`

### Transaction Constraints

- Max size: 1232 bytes (use Address Lookup Tables for more accounts)
- Max accounts: 64 (up to 256 with ALTs)
- Blockhash validity: ~60 seconds (~150 slots)

### Serialization

Anchor uses Borsh + 8-byte discriminator prefix. Native programs use Borsh directly.

## Frontend Integration

@solana/kit (new) and @solana/web3.js (legacy) patterns → [references/web3js.md](references/web3js.md)

Quick example — send SOL with Kit:
```typescript
import { createSolanaRpc, address, lamports } from '@solana/kit';
import { getTransferSolInstruction } from '@solana-program/system';

const rpc = createSolanaRpc('https://api.devnet.solana.com');
const ix = getTransferSolInstruction({
  source: signer,
  destination: address('...'),
  amount: lamports(1_000_000_000n), // 1 SOL
});
```

### Codama Client Generation (Modern Approach)

The `kit/nextjs-anchor` template uses Codama to generate type-safe TypeScript clients from Anchor IDLs. After `anchor build`, Codama reads the IDL and generates instruction builders, account decoders, and PDA helpers.

Details → [references/templates.md](references/templates.md) (Codama section)

## Token Development

SPL tokens, Token Extensions (Token-2022), ATAs → [references/tokens.md](references/tokens.md)

Quick — create a token:
```bash
spl-token create-token
spl-token create-account <MINT_ADDRESS>
spl-token mint <MINT_ADDRESS> 1000
```

Token-2022 extensions: transfer fees, non-transferable, confidential transfers, transfer hooks, metadata pointer, interest-bearing, permanent delegate, group/member.

## NFT Development

Metaplex Core, Token Metadata, compressed NFTs → [references/nfts.md](references/nfts.md)

## DeFi Patterns

AMMs, lending, vaults, oracles → [references/defi-primitives.md](references/defi-primitives.md)

## Actions & Blinks

Solana Actions (API endpoints returning signable txs) and Blinks (shareable URLs) → [references/actions-blinks.md](references/actions-blinks.md)

## Deployment

Full deployment guide → [references/deployment.md](references/deployment.md)

Quick deploy:
```bash
solana config set --url devnet
solana airdrop 2
anchor build
anchor deploy
```

Or use the deploy script:
```bash
bash scripts/deploy.sh devnet
bash scripts/deploy.sh mainnet
```

## Common Errors & Fixes

Full error reference → [references/common-errors.md](references/common-errors.md)

| Error | Cause | Fix |
|-------|-------|-----|
| `AccountNotInitialized` | Account doesn't exist yet | Initialize with `init` or `create_account` |
| `InsufficientFundsForRent` | Not enough lamports | Calculate `Rent::get()?.minimum_balance(data_len)` |
| `ProgramFailedToComplete` | Exceeded compute budget | `ComputeBudgetInstruction::set_compute_unit_limit()` |
| `ConstraintSeeds` | PDA seeds don't match | Verify seeds order and types match exactly |
| `ConstraintHasOne` | `has_one` field mismatch | Account field must match account name in struct |
| `BlockhashNotFound` | Transaction too old | Get fresh blockhash, retry within ~60s |
| `TransactionTooLarge` | >1232 bytes | Use Address Lookup Tables or split txs |
| `AccountAlreadyInUse` | Re-init existing account | Use `init_if_needed` or check existence first |

## Ecosystem

Key protocols and APIs → [references/ecosystem.md](references/ecosystem.md)

| Protocol | Use Case |
|----------|----------|
| **Jupiter** | Swap aggregation, DCA, limit orders |
| **Helius** | RPC, DAS API, webhooks |
| **Jito** | Bundles, tips, MEV protection |
| **Pyth** | Oracle price feeds |
| **Metaplex** | NFTs, tokens, metadata |
| **Squads** | Multisig |
