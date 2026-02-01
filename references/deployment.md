# Deployment Guide

From local development to mainnet deployment, upgrades, and verification.

## Solana CLI Setup

```bash
# Install Solana CLI
sh -c "$(curl -sSfL https://release.anza.xyz/stable/install)"

# Verify
solana --version

# Generate keypair (if needed)
solana-keygen new -o ~/.config/solana/id.json

# Check your address
solana address

# Check balance
solana balance
```

## Network Configuration

```bash
# Devnet
solana config set --url devnet
# or: solana config set --url https://api.devnet.solana.com

# Mainnet
solana config set --url mainnet-beta
# or: solana config set --url https://api.mainnet-beta.solana.com

# Custom RPC (recommended for mainnet)
solana config set --url https://your-rpc-provider.com

# Check current config
solana config get
```

## Devnet Airdrop

```bash
# Get 2 SOL on devnet
solana airdrop 2

# To specific address
solana airdrop 2 <ADDRESS>

# If rate-limited, use web faucet:
# https://faucet.solana.com
```

## Anchor Deployment

### Build

```bash
anchor build

# This generates:
# target/deploy/my_program.so         (compiled program)
# target/deploy/my_program-keypair.json (program keypair)
# target/types/my_program.ts          (TypeScript types)
# target/idl/my_program.json          (IDL)
```

### Get Program ID

```bash
# From the generated keypair
solana address -k target/deploy/my_program-keypair.json
```

Update `declare_id!()` in `lib.rs` and `[programs.devnet]` in `Anchor.toml`:

```toml
[programs.devnet]
my_program = "YourProgramIdHere..."

[programs.mainnet]
my_program = "YourProgramIdHere..."
```

### Deploy

```bash
# Deploy to configured network
anchor deploy

# Deploy to specific network
anchor deploy --provider.cluster devnet

# With specific wallet
anchor deploy --provider.wallet ~/.config/solana/id.json
```

### Upgrade

```bash
# Build new version
anchor build

# Deploy upgrade
anchor upgrade target/deploy/my_program.so --program-id <PROGRAM_ID>
```

## Native Program Deployment

```bash
# Build
cargo build-sbf

# Deploy
solana program deploy target/deploy/my_program.so

# Deploy with specific keypair (to get deterministic address)
solana program deploy target/deploy/my_program.so --program-id target/deploy/my_program-keypair.json
```

## Program ID Management

### First Deploy (generate new)

```bash
# Generate program keypair
solana-keygen new -o target/deploy/my_program-keypair.json

# Get the address
solana address -k target/deploy/my_program-keypair.json
# → outputs: <PROGRAM_ID>

# Update in code
# lib.rs: declare_id!("<PROGRAM_ID>");
# Anchor.toml: my_program = "<PROGRAM_ID>"
```

### Subsequent Deploys

The program ID stays the same. Just build and deploy/upgrade.

## Upgrade Authority

```bash
# Check upgrade authority
solana program show <PROGRAM_ID>

# Transfer upgrade authority
solana program set-upgrade-authority <PROGRAM_ID> \
  --new-upgrade-authority <NEW_AUTHORITY_PUBKEY>

# Make program immutable (IRREVERSIBLE!)
solana program set-upgrade-authority <PROGRAM_ID> --final

# Close program and recover SOL (removes program)
solana program close <PROGRAM_ID>
```

## Multi-sig Upgrades (Squads)

For production programs, use a multisig for upgrade authority:

```bash
# Transfer authority to Squads vault
solana program set-upgrade-authority <PROGRAM_ID> \
  --new-upgrade-authority <SQUADS_VAULT_ADDRESS>
```

Then upgrades require multisig approval through Squads UI or SDK.

## IDL Publishing (Anchor)

```bash
# Publish IDL on-chain (so clients can fetch it)
anchor idl init <PROGRAM_ID> --filepath target/idl/my_program.json

# Update IDL
anchor idl upgrade <PROGRAM_ID> --filepath target/idl/my_program.json

# Fetch published IDL
anchor idl fetch <PROGRAM_ID>
```

## Verifiable Builds

### Anchor Verify

```bash
# Install anchor-cli with verify support
cargo install --git https://github.com/coral-xyz/anchor anchor-cli

# Build verifiable (uses Docker)
anchor build --verifiable

# Verify against deployed program
anchor verify <PROGRAM_ID>
```

### Anchor.toml for Verifiable Builds

```toml
[programs.mainnet]
my_program = "YourProgramId..."

[registry]
url = "https://api.apr.dev"

[provider]
cluster = "mainnet"
wallet = "~/.config/solana/id.json"

[scripts]
test = "yarn run ts-mocha -p ./tsconfig.json -t 1000000 tests/**/*.ts"
```

## Deployment Checklist

### Pre-deploy (devnet)
- [ ] All tests pass (`anchor test`)
- [ ] Program ID matches `declare_id!()` and `Anchor.toml`
- [ ] Account sizes are correct (can't shrink after deploy)
- [ ] Error messages are clear
- [ ] Events emit correctly

### Pre-deploy (mainnet)
- [ ] Audited (or at minimum: self-reviewed thoroughly)
- [ ] Tested on devnet with real flows
- [ ] Upgrade authority set to multisig (Squads)
- [ ] Verifiable build passes
- [ ] IDL published
- [ ] Priority fees configured for users
- [ ] Rate-limited RPC endpoint (not public RPC)
- [ ] Monitoring/alerting set up

### Post-deploy
- [ ] Verify program on-chain: `anchor verify <PROGRAM_ID>`
- [ ] Test all instructions on live network
- [ ] Publish IDL: `anchor idl init <PROGRAM_ID>`
- [ ] Document program ID in repo

## Environment-Specific Anchor.toml

```toml
[toolchain]
anchor_version = "0.30.1"
solana_version = "1.18.17"

[features]
seeds = false
skip-lint = false

[programs.localnet]
my_program = "YourProgramId..."

[programs.devnet]
my_program = "YourProgramId..."

[programs.mainnet]
my_program = "YourProgramId..."

[provider]
cluster = "Localnet"
wallet = "~/.config/solana/id.json"

[scripts]
test = "yarn run ts-mocha -p ./tsconfig.json -t 1000000 tests/**/*.ts"
```

## Common Mistakes

1. **Program ID mismatch**: `declare_id!()` must match the keypair used to deploy
2. **Deploying to wrong network**: Always check `solana config get` before deploying
3. **Insufficient SOL**: Deployment costs SOL for rent — check balance first
4. **Forgetting to rebuild**: Must `anchor build` before `anchor deploy` with new changes
5. **Lost upgrade authority keypair**: If you lose the key, you can never upgrade. Use multisig.
6. **Account size too small**: Can't shrink accounts after deploy — pad generously
7. **Public RPC for mainnet**: Will hit rate limits — use Helius, QuickNode, or similar
