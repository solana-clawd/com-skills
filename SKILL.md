---
name: solana-developer
description: The definitive Solana development skill for AI agents. Use when building Solana programs (Anchor or native Rust), creating dApps with wallet integration, working with SPL tokens and Token Extensions, NFTs (Metaplex/compressed), DeFi primitives (AMMs, lending, vaults), Solana Actions/Blinks, or deploying to devnet/mainnet. Covers the full Solana development lifecycle from scaffolding to deployment, including common errors and ecosystem integrations (Jupiter, Helius, Jito, DAS API).
---

# Solana Developer

Full Solana development lifecycle for AI agents: scaffold → build → test → deploy.

## Quick Start

**Recommended: Use official Solana Foundation templates via `create-solana-dapp`:**

```bash
# Interactive setup (picks template for you)
npx create-solana-dapp@latest

# Or specify a template directly:
npx create-solana-dapp@latest -t solana-foundation/templates/kit/nextjs-anchor
```

**Official Templates (https://solana.com/developers/templates):**

| Template | Stack | Use Case |
|----------|-------|----------|
| `kit/nextjs` | Next.js + @solana/kit | Frontend starter |
| `kit/nextjs-anchor` | Next.js + Anchor vault | Full-stack with program |
| `kit/react-vite` | React Vite + @solana/kit | Lightweight frontend |
| `kit/react-vite-anchor` | React Vite + Anchor | Lightweight full-stack |
| `mobile/kit-expo-minimal` | Expo + Solana Kit | Mobile app |
| `community/drift-hello-world` | Next.js + Drift | DeFi/perps |
| `community/merkle-airdrop` | Next.js + Merkle tree | Token distribution |
| `community/zk-compression-airdrop` | Next.js + ZK Compression | Compressed airdrop |
| `community/phantom-embedded-react` | Next.js + Phantom SDK | Embedded wallets |
| `community/supabase-auth` | Supabase + Solana | Wallet authentication |
| `community/x402-template` | Next.js + X402 | Payment protocol |
| `pinocchio/pinocchio-counter` | Pinocchio | Native program (no Anchor) |

> **Note:** `@solana/kit` is the modern SDK (recommended). `@solana/web3.js` is legacy but widely used. See references/web3js.md for both.

**Alternative: Custom scaffold scripts (when you need more control):**

```bash
bash scripts/scaffold-anchor.sh my-project   # Anchor project
bash scripts/scaffold-native.sh my-project   # Native Rust program
bash scripts/airdrop.sh                       # Get devnet SOL
bash scripts/deploy.sh devnet                 # Deploy
```

## Choose Your Path

| Path | When to use | Reference |
|------|-------------|-----------|
| **Anchor** | Most projects. Handles boilerplate, validation, serialization | [references/anchor.md](references/anchor.md) |
| **Native Rust** | Max control, minimal dependencies, learning internals | [references/native-programs.md](references/native-programs.md) |

## Core Concepts

### Account Model

Everything on Solana is an account. Programs are stateless — they read/write to accounts passed in.

```
Account {
  lamports: u64,        // Balance in lamports (1 SOL = 1_000_000_000 lamports)
  data: Vec<u8>,        // Arbitrary data (program state)
  owner: Pubkey,        // Program that owns this account
  executable: bool,     // Is this a program?
  rent_epoch: u64,      // When rent was last collected
}
```

**Key rules:**
- Only the owner program can modify `data` and debit `lamports`
- Anyone can credit lamports to any account
- Accounts must hold enough lamports to be rent-exempt (2 years rent minimum)
- Rent-exempt minimum ≈ `data.len() * 6.96 lamports/byte + 890_880 base`

### Program Derived Addresses (PDAs)

Deterministic addresses derived from seeds + program ID. No private key exists.

```rust
// Derive a PDA
let (pda, bump) = Pubkey::find_program_address(
    &[b"vault", user.key().as_ref()],
    &program_id,
);
```

PDAs let programs sign for accounts via `invoke_signed`. Always store the bump seed.

### Cross-Program Invocations (CPIs)

Programs calling other programs:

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

- Default: 200,000 compute units (CU) per instruction
- Max per tx: 1,400,000 CU
- Request more: `ComputeBudgetInstruction::set_compute_unit_limit(400_000)`
- Priority fees: `ComputeBudgetInstruction::set_compute_unit_price(micro_lamports)`

### Transaction Constraints

- Max transaction size: 1232 bytes
- Max accounts per tx: 64 (with ALTs, up to 256)
- Max instructions per tx: limited by size/compute
- Blockhash validity: ~60 seconds (~150 slots)

### Serialization

Solana uses Borsh (Binary Object Representation Serializer for Hashing):
```rust
#[derive(BorshSerialize, BorshDeserialize)]
pub struct MyData {
    pub value: u64,
    pub name: String,
}
```

Anchor adds an 8-byte discriminator prefix to all accounts and instructions.

## Frontend Integration

Full wallet-adapter setup with @solana/web3.js → [references/web3js.md](references/web3js.md)

Quick example — send a transaction:
```typescript
import { Connection, PublicKey, Transaction, SystemProgram } from '@solana/web3.js';

const connection = new Connection('https://api.devnet.solana.com');
const tx = new Transaction().add(
  SystemProgram.transfer({
    fromPubkey: wallet.publicKey,
    toPubkey: new PublicKey('...'),
    lamports: 1_000_000_000, // 1 SOL
  })
);
const sig = await sendTransaction(tx, connection);
await connection.confirmTransaction(sig, 'confirmed');
```

Starter template: [assets/frontend-starter/](assets/frontend-starter/)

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

Metaplex, compressed NFTs, Core → [references/nfts.md](references/nfts.md)

## DeFi Patterns

AMMs, lending, vaults, oracles → [references/defi-primitives.md](references/defi-primitives.md)

## Actions & Blinks

Solana Actions (API endpoints returning signable txs) and Blinks (shareable URLs) → [references/actions-blinks.md](references/actions-blinks.md)

## Deployment

Full deployment guide → [references/deployment.md](references/deployment.md)

Quick deploy:
```bash
# Configure for devnet
solana config set --url devnet
solana airdrop 2

# Build and deploy (Anchor)
anchor build
anchor deploy

# Get program ID
solana address -k target/deploy/my_program-keypair.json
```

Verify program:
```bash
bash scripts/verify-program.sh <PROGRAM_ID>
```

## Common Errors & Fixes

Full error reference → [references/common-errors.md](references/common-errors.md)

| Error | Cause | Fix |
|-------|-------|-----|
| `AccountNotInitialized` | Account doesn't exist yet | Initialize with `init` constraint or `create_account` |
| `InsufficientFundsForRent` | Not enough lamports for rent | Calculate: `Rent::get()?.minimum_balance(data_len)` |
| `ProgramFailedToComplete` | Exceeded compute budget | Add `ComputeBudgetInstruction::set_compute_unit_limit()` |
| `ConstraintSeeds` | PDA seeds don't match | Verify seeds order and types match exactly |
| `ConstraintHasOne` | `has_one` field mismatch | Account field must match the account name in struct |
| `BlockhashNotFound` | Transaction too old | Get fresh blockhash, retry within ~60s |
| `TransactionTooLarge` | >1232 bytes | Use Address Lookup Tables or split into multiple txs |
| `AccountAlreadyInUse` | Re-initializing existing account | Add `init_if_needed` or check if account exists first |
| `0x1` (Anchor) | InsufficientFunds | Ensure payer has enough SOL |
| `0x0` (Anchor) | Custom error at index 0 | Check your `#[error_code]` enum |

## Ecosystem

Key protocols and APIs → [references/ecosystem.md](references/ecosystem.md)

| Protocol | Use Case | Quick Link |
|----------|----------|------------|
| **Jupiter** | Swap aggregation, DCA, limit orders | `https://station.jup.ag/docs` |
| **Helius** | RPC, DAS API, webhooks | `https://docs.helius.dev` |
| **Jito** | Bundles, tips, MEV protection | `https://jito-labs.gitbook.io` |
| **Pyth** | Oracle price feeds | `https://docs.pyth.network` |
| **Metaplex** | NFTs, tokens, metadata | `https://developers.metaplex.com` |
| **Squads** | Multisig | `https://docs.squads.so` |

## Starter Templates

- **Anchor program**: [assets/anchor-starter/](assets/anchor-starter/) — working program with init, PDA, events, errors, tests
- **React frontend**: [assets/frontend-starter/](assets/frontend-starter/) — Vite + React + TypeScript + wallet-adapter + Tailwind
