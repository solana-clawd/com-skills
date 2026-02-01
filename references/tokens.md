# SPL Tokens & Token Extensions

Creating, managing, and extending tokens on Solana.

## SPL Token Basics

### Create a Token (CLI)

```bash
# Create mint
spl-token create-token
# Output: Creating token <MINT_ADDRESS>

# Create token account
spl-token create-account <MINT_ADDRESS>

# Mint tokens
spl-token mint <MINT_ADDRESS> 1000

# Transfer
spl-token transfer <MINT_ADDRESS> 100 <RECIPIENT_WALLET>

# Burn
spl-token burn <TOKEN_ACCOUNT> 50

# Check balance
spl-token balance <MINT_ADDRESS>

# View supply
spl-token supply <MINT_ADDRESS>
```

### Create a Token (JavaScript)

```typescript
import {
  createMint,
  getOrCreateAssociatedTokenAccount,
  mintTo,
  transfer,
  burn,
  getMint,
  getAccount,
  TOKEN_PROGRAM_ID,
  ASSOCIATED_TOKEN_PROGRAM_ID,
} from '@solana/spl-token';

// Create mint (6 decimals like USDC)
const mint = await createMint(
  connection,
  payer,           // fee payer
  mintAuthority,   // mint authority
  freezeAuthority, // freeze authority (null to disable)
  6                // decimals
);

// Get/create associated token account
const ata = await getOrCreateAssociatedTokenAccount(
  connection,
  payer,
  mint,
  owner  // wallet that will own the tokens
);

// Mint tokens (1000 tokens with 6 decimals = 1_000_000_000)
await mintTo(
  connection,
  payer,
  mint,
  ata.address,
  mintAuthority,
  1_000_000_000  // amount in smallest unit
);

// Transfer tokens
await transfer(
  connection,
  payer,
  sourceAta.address,
  destAta.address,
  owner,
  500_000_000  // 500 tokens
);
```

## Associated Token Accounts (ATAs)

Every wallet has one ATA per mint. Derive it deterministically:

```typescript
import { getAssociatedTokenAddressSync } from '@solana/spl-token';

const ata = getAssociatedTokenAddressSync(
  mint,          // mint address
  walletPubkey,  // owner
  false,         // allowOwnerOffCurve (true for PDAs)
  TOKEN_PROGRAM_ID,
  ASSOCIATED_TOKEN_PROGRAM_ID,
);
```

**Creating ATAs in Anchor:**

```rust
#[account(
    init_if_needed,
    payer = user,
    associated_token::mint = mint,
    associated_token::authority = user,
)]
pub user_ata: Account<'info, TokenAccount>,
pub associated_token_program: Program<'info, AssociatedToken>,
```

## Token Metadata (Metaplex)

```typescript
import { createV1, TokenStandard } from '@metaplex-foundation/mpl-token-metadata';
import { createUmi } from '@metaplex-foundation/umi-bundle-defaults';

const umi = createUmi(rpcUrl).use(mplTokenMetadata());

await createV1(umi, {
  mint: mint.publicKey,
  authority: umi.identity,
  name: 'My Token',
  symbol: 'MTK',
  uri: 'https://arweave.net/metadata.json',
  sellerFeeBasisPoints: percentAmount(0),
  tokenStandard: TokenStandard.Fungible,
}).sendAndConfirm(umi);
```

Metadata JSON schema (hosted on Arweave/IPFS):
```json
{
  "name": "My Token",
  "symbol": "MTK",
  "description": "A fungible token",
  "image": "https://arweave.net/image.png"
}
```

## Wrapping SOL (wSOL)

```typescript
import { NATIVE_MINT, createSyncNativeInstruction } from '@solana/spl-token';

// NATIVE_MINT = So11111111111111111111111111111111111111112

// Wrap SOL: create wSOL account, transfer SOL, sync
const ata = await getOrCreateAssociatedTokenAccount(
  connection, payer, NATIVE_MINT, owner
);

// Transfer SOL to the wSOL account
const tx = new Transaction().add(
  SystemProgram.transfer({
    fromPubkey: owner,
    toPubkey: ata.address,
    lamports: 1_000_000_000, // 1 SOL
  }),
  createSyncNativeInstruction(ata.address)
);

// Unwrap: just close the wSOL account
import { closeAccount } from '@solana/spl-token';
await closeAccount(connection, payer, ata.address, owner, owner);
```

## Token Extensions (Token-2022)

Use `TOKEN_2022_PROGRAM_ID` instead of `TOKEN_PROGRAM_ID`.

### Transfer Fees

```typescript
import {
  createInitializeTransferFeeConfigInstruction,
  TOKEN_2022_PROGRAM_ID,
} from '@solana/spl-token';

// During mint creation, add transfer fee extension
const extensions = [ExtensionType.TransferFeeConfig];
const mintLen = getMintLen(extensions);
const lamports = await connection.getMinimumBalanceForRentExemption(mintLen);

const tx = new Transaction().add(
  SystemProgram.createAccount({
    fromPubkey: payer,
    newAccountPubkey: mint.publicKey,
    space: mintLen,
    lamports,
    programId: TOKEN_2022_PROGRAM_ID,
  }),
  createInitializeTransferFeeConfigInstruction(
    mint.publicKey,
    transferFeeAuthority,    // can update fees
    withdrawAuthority,       // can withdraw collected fees
    250,                     // 2.5% (basis points)
    BigInt(5_000_000_000),  // max fee (5000 tokens)
    TOKEN_2022_PROGRAM_ID,
  ),
  createInitializeMintInstruction(
    mint.publicKey, 6, mintAuthority, null, TOKEN_2022_PROGRAM_ID
  ),
);
```

### Non-Transferable (Soulbound)

```typescript
import { createInitializeNonTransferableMintInstruction } from '@solana/spl-token';

// Add before initializeMint
tx.add(
  createInitializeNonTransferableMintInstruction(
    mint.publicKey,
    TOKEN_2022_PROGRAM_ID,
  )
);
```

### Permanent Delegate

```typescript
import { createInitializePermanentDelegateInstruction } from '@solana/spl-token';

tx.add(
  createInitializePermanentDelegateInstruction(
    mint.publicKey,
    delegateAuthority,  // can transfer/burn from any account
    TOKEN_2022_PROGRAM_ID,
  )
);
```

### Transfer Hook

```typescript
import { createInitializeTransferHookInstruction } from '@solana/spl-token';

tx.add(
  createInitializeTransferHookInstruction(
    mint.publicKey,
    authority,
    transferHookProgramId,  // your custom program
    TOKEN_2022_PROGRAM_ID,
  )
);
```

The transfer hook program receives a CPI on every transfer and can add custom logic (KYC checks, royalties, logging).

### Metadata Pointer + Token Metadata Extension

Embed metadata directly in the mint (no separate Metaplex account needed):

```typescript
import {
  createInitializeMetadataPointerInstruction,
  createInitializeMintInstruction,
  TYPE_SIZE, LENGTH_SIZE,
} from '@solana/spl-token';
import {
  createInitializeInstruction,
  pack,
  TokenMetadata,
} from '@solana/spl-token-metadata';

const metadata: TokenMetadata = {
  mint: mintKeypair.publicKey,
  name: 'My Token',
  symbol: 'MTK',
  uri: 'https://example.com/metadata.json',
  additionalMetadata: [['key', 'value']],
};

const mintLen = getMintLen([ExtensionType.MetadataPointer]);
const metadataLen = TYPE_SIZE + LENGTH_SIZE + pack(metadata).length;

const tx = new Transaction().add(
  SystemProgram.createAccount({
    fromPubkey: payer,
    newAccountPubkey: mintKeypair.publicKey,
    space: mintLen + metadataLen,
    lamports: await connection.getMinimumBalanceForRentExemption(mintLen + metadataLen),
    programId: TOKEN_2022_PROGRAM_ID,
  }),
  createInitializeMetadataPointerInstruction(
    mintKeypair.publicKey,
    authority,
    mintKeypair.publicKey,  // metadata lives on the mint itself
    TOKEN_2022_PROGRAM_ID,
  ),
  createInitializeMintInstruction(
    mintKeypair.publicKey, 9, mintAuthority, null, TOKEN_2022_PROGRAM_ID
  ),
  createInitializeInstruction({
    programId: TOKEN_2022_PROGRAM_ID,
    mint: mintKeypair.publicKey,
    metadata: mintKeypair.publicKey,
    name: metadata.name,
    symbol: metadata.symbol,
    uri: metadata.uri,
    mintAuthority,
    updateAuthority: authority,
  }),
);
```

### Interest-Bearing

```typescript
import { createInitializeInterestBearingMintInstruction } from '@solana/spl-token';

tx.add(
  createInitializeInterestBearingMintInstruction(
    mint.publicKey,
    rateAuthority,
    1000, // 10% annual rate (basis points)
    TOKEN_2022_PROGRAM_ID,
  )
);
```

### Group / Member (Token Groups)

```typescript
import {
  createInitializeGroupInstruction,
  createInitializeMemberInstruction,
} from '@solana/spl-token';

// Initialize group (on the collection mint)
tx.add(createInitializeGroupInstruction({
  programId: TOKEN_2022_PROGRAM_ID,
  group: groupMint.publicKey,
  mint: groupMint.publicKey,
  mintAuthority: authority,
  updateAuthority: authority,
  maxSize: 10000,
}));

// Add member
tx.add(createInitializeMemberInstruction({
  programId: TOKEN_2022_PROGRAM_ID,
  member: memberMint.publicKey,
  memberMint: memberMint.publicKey,
  group: groupMint.publicKey,
  groupUpdateAuthority: authority,
}));
```

## Common Mistakes

1. **Wrong program ID**: Token-2022 uses `TOKEN_2022_PROGRAM_ID`, not `TOKEN_PROGRAM_ID`
2. **Decimals confusion**: Amount of 1 token with 6 decimals = 1_000_000 in raw
3. **Missing ATA creation**: Must create ATA before transferring to a new wallet
4. **allowOwnerOffCurve**: Must be `true` when deriving ATAs for PDA owners
5. **Extension order**: Some extensions must be initialized before `initializeMint`
6. **Forgetting sync native**: After transferring SOL to wSOL account, must call `syncNative`
7. **Transfer hook CPI**: Transfers to Token-2022 tokens with hooks need extra accounts
