# Solana Client Libraries

Two libraries: **@solana/kit** (new, recommended) and **@solana/web3.js v1** (legacy, widely used).

## @solana/kit (Recommended for New Projects)

Modern, tree-shakeable, type-safe. Successor to web3.js.

### Install

```bash
npm install @solana/kit
```

### RPC Connection

```typescript
import { createSolanaRpc, createSolanaRpcSubscriptions } from '@solana/kit';

const rpc = createSolanaRpc('https://api.devnet.solana.com');
const rpcSubscriptions = createSolanaRpcSubscriptions('wss://api.devnet.solana.com');

// Get balance
const balance = await rpc.getBalance(address('...')).send();
console.log(`Balance: ${balance.value} lamports`);
```

### Addresses and Keypairs

```typescript
import { address, generateKeyPairSigner, createKeyPairSignerFromBytes } from '@solana/kit';

// From string
const myAddress = address('11111111111111111111111111111111');

// Generate new keypair signer
const signer = await generateKeyPairSigner();
console.log(signer.address);

// From secret key bytes
const signer = await createKeyPairSignerFromBytes(secretKeyBytes);
```

### Building and Sending Transactions

```typescript
import {
  createSolanaRpc,
  pipe,
  createTransactionMessage,
  setTransactionMessageFeePayer,
  setTransactionMessageLifetimeUsingBlockhash,
  appendTransactionMessageInstruction,
  signTransactionMessageWithSigners,
  sendAndConfirmTransactionFactory,
  address,
  lamports,
} from '@solana/kit';
import { getTransferSolInstruction } from '@solana-program/system';

const rpc = createSolanaRpc('https://api.devnet.solana.com');
const sendAndConfirm = sendAndConfirmTransactionFactory({ rpc, rpcSubscriptions });

// Build transaction
const { value: latestBlockhash } = await rpc.getLatestBlockhash().send();

const message = pipe(
  createTransactionMessage({ version: 0 }),
  m => setTransactionMessageFeePayer(signer.address, m),
  m => setTransactionMessageLifetimeUsingBlockhash(latestBlockhash, m),
  m => appendTransactionMessageInstruction(
    getTransferSolInstruction({
      source: signer,
      destination: address('RecipientAddressHere...'),
      amount: lamports(1_000_000_000n), // 1 SOL
    }),
    m,
  ),
);

// Sign and send
const signedTx = await signTransactionMessageWithSigners(message);
await sendAndConfirm(signedTx, { commitment: 'confirmed' });
```

### PDA Derivation

```typescript
import { getProgramDerivedAddress, getAddressEncoder } from '@solana/kit';

const addressEncoder = getAddressEncoder();

const [pda, bump] = await getProgramDerivedAddress({
  programAddress: address('YourProgramId...'),
  seeds: [
    'vault',
    addressEncoder.encode(userAddress),
  ],
});
```

### Reading Account Data

```typescript
const accountInfo = await rpc.getAccountInfo(myAddress, {
  encoding: 'base64',
}).send();

// Multiple accounts
const accounts = await rpc.getMultipleAccounts([addr1, addr2], {
  encoding: 'base64',
}).send();
```

### Compute Budget and Priority Fees

```typescript
import {
  getSetComputeUnitLimitInstruction,
  getSetComputeUnitPriceInstruction,
} from '@solana-program/compute-budget';

const message = pipe(
  createTransactionMessage({ version: 0 }),
  m => setTransactionMessageFeePayer(signer.address, m),
  m => setTransactionMessageLifetimeUsingBlockhash(latestBlockhash, m),
  m => appendTransactionMessageInstruction(
    getSetComputeUnitLimitInstruction({ units: 200_000 }),
    m,
  ),
  m => appendTransactionMessageInstruction(
    getSetComputeUnitPriceInstruction({ microLamports: 50_000n }),
    m,
  ),
  m => appendTransactionMessageInstruction(yourInstruction, m),
);
```

### Wallet Adapter with Kit

The Kit templates use `@solana/wallet-adapter-react` for wallet connection — same adapter, different transaction building:

```tsx
import { useConnection, useWallet } from '@solana/wallet-adapter-react';
import { WalletMultiButton } from '@solana/wallet-adapter-react-ui';

function MyComponent() {
  const { publicKey, sendTransaction } = useWallet();
  // Build transactions using Kit's pipe pattern above
  // Use sendTransaction from wallet adapter to send
}
```

### Subscribing to Account Changes

```typescript
const abortController = new AbortController();

const notifications = await rpcSubscriptions
  .accountNotifications(myAddress, { commitment: 'confirmed' })
  .subscribe({ abortSignal: abortController.signal });

for await (const notification of notifications) {
  console.log('Account changed:', notification);
}

// Cleanup
abortController.abort();
```

---

## @solana/web3.js v1 (Legacy)

Widely used, abundant examples. Still valid for existing projects.

### Core Imports

```typescript
import {
  Connection,
  PublicKey,
  Keypair,
  Transaction,
  SystemProgram,
  LAMPORTS_PER_SOL,
  sendAndConfirmTransaction,
  ComputeBudgetProgram,
} from '@solana/web3.js';
```

### Connection

```typescript
const connection = new Connection('https://api.devnet.solana.com', 'confirmed');
```

### Keypairs

```typescript
const keypair = Keypair.generate();
const keypair = Keypair.fromSecretKey(Uint8Array.from(secretKeyArray));

// From file
import fs from 'fs';
const secret = JSON.parse(fs.readFileSync('~/.config/solana/id.json', 'utf-8'));
const keypair = Keypair.fromSecretKey(Uint8Array.from(secret));
```

### Building Transactions

```typescript
const tx = new Transaction().add(
  SystemProgram.transfer({
    fromPubkey: sender.publicKey,
    toPubkey: new PublicKey('...'),
    lamports: 0.1 * LAMPORTS_PER_SOL,
  })
);
const sig = await sendAndConfirmTransaction(connection, tx, [sender]);
```

### Priority Fees

```typescript
const tx = new Transaction();
tx.add(ComputeBudgetProgram.setComputeUnitLimit({ units: 200_000 }));
tx.add(ComputeBudgetProgram.setComputeUnitPrice({ microLamports: 50_000 }));
tx.add(yourInstruction);
```

### PDA Derivation

```typescript
const [pda, bump] = PublicKey.findProgramAddressSync(
  [Buffer.from("vault"), userPublicKey.toBuffer(), mintPublicKey.toBuffer()],
  programId
);
```

### Wallet Adapter Setup (React)

```bash
npm install @solana/wallet-adapter-base @solana/wallet-adapter-react \
  @solana/wallet-adapter-react-ui @solana/wallet-adapter-wallets @solana/web3.js
```

```tsx
import { ConnectionProvider, WalletProvider } from '@solana/wallet-adapter-react';
import { WalletModalProvider } from '@solana/wallet-adapter-react-ui';
import { PhantomWalletAdapter, SolflareWalletAdapter } from '@solana/wallet-adapter-wallets';
import '@solana/wallet-adapter-react-ui/styles.css';

const endpoint = 'https://api.devnet.solana.com';
const wallets = [new PhantomWalletAdapter(), new SolflareWalletAdapter()];

function App() {
  return (
    <ConnectionProvider endpoint={endpoint}>
      <WalletProvider wallets={wallets} autoConnect>
        <WalletModalProvider>
          <YourApp />
        </WalletModalProvider>
      </WalletProvider>
    </ConnectionProvider>
  );
}
```

### Using the Wallet

```tsx
import { useConnection, useWallet } from '@solana/wallet-adapter-react';
import { WalletMultiButton } from '@solana/wallet-adapter-react-ui';

function YourComponent() {
  const { connection } = useConnection();
  const { publicKey, sendTransaction } = useWallet();

  const handleClick = async () => {
    if (!publicKey) return;
    const tx = new Transaction().add(
      SystemProgram.transfer({
        fromPubkey: publicKey,
        toPubkey: new PublicKey('...'),
        lamports: LAMPORTS_PER_SOL * 0.01,
      })
    );
    const sig = await sendTransaction(tx, connection);
    await connection.confirmTransaction(sig, 'confirmed');
  };

  return (
    <div>
      <WalletMultiButton />
      {publicKey && <button onClick={handleClick}>Send 0.01 SOL</button>}
    </div>
  );
}
```

### Anchor Client (web3.js)

```typescript
import { Program, AnchorProvider, setProvider } from '@coral-xyz/anchor';
import { IDL, MyProgram } from './idl';

const provider = new AnchorProvider(connection, wallet, { commitment: 'confirmed' });
setProvider(provider);
const program = new Program<MyProgram>(IDL, programId, provider);

// Call instructions
await program.methods
  .initialize("my-name")
  .accounts({
    myAccount: pda,
    authority: wallet.publicKey,
    systemProgram: SystemProgram.programId,
  })
  .rpc();

// Fetch account data
const account = await program.account.myAccount.fetch(pda);

// Fetch all accounts of a type
const allAccounts = await program.account.myAccount.all();

// Filter by field (memcmp)
const filtered = await program.account.myAccount.all([
  { memcmp: { offset: 8, bytes: wallet.publicKey.toBase58() } },
]);

// Events
const listener = program.addEventListener('AccountCreated', (event) => {
  console.log('New account:', event.authority.toBase58());
});
program.removeEventListener(listener);
```

### Versioned Transactions & Address Lookup Tables

```typescript
import { TransactionMessage, VersionedTransaction } from '@solana/web3.js';

const messageV0 = new TransactionMessage({
  payerKey: payer.publicKey,
  recentBlockhash: (await connection.getLatestBlockhash()).blockhash,
  instructions: [ix1, ix2],
}).compileToV0Message(lookupTableAccounts);

const tx = new VersionedTransaction(messageV0);
tx.sign([payer]);
const sig = await connection.sendTransaction(tx);
```

### Transaction Confirmation Strategies

```typescript
// Strategy 1: Simple
const sig = await sendAndConfirmTransaction(connection, tx, [signer]);

// Strategy 2: With block height expiry
const sig = await connection.sendRawTransaction(tx.serialize());
const { blockhash, lastValidBlockHeight } = await connection.getLatestBlockhash();
await connection.confirmTransaction({ signature: sig, blockhash, lastValidBlockHeight }, 'confirmed');

// Strategy 3: Polling (most reliable)
async function confirmWithPolling(sig: string, maxRetries = 30) {
  for (let i = 0; i < maxRetries; i++) {
    const status = await connection.getSignatureStatus(sig);
    if (status.value?.confirmationStatus === 'confirmed' ||
        status.value?.confirmationStatus === 'finalized') return status;
    await new Promise(r => setTimeout(r, 1000));
  }
  throw new Error('Confirmation timeout');
}
```

---

## Kit vs Web3.js Quick Comparison

| Feature | @solana/kit | @solana/web3.js v1 |
|---------|-------------|-------------------|
| Tree-shaking | ✅ Full | ❌ Monolithic bundle |
| BigInt native | ✅ `lamports(1_000_000_000n)` | ❌ Uses `number` (overflow risk) |
| Transaction building | Functional `pipe()` | Imperative `new Transaction().add()` |
| Type safety | ✅ Branded types (`Address`, `Lamports`) | ⚠️ Basic types |
| Codama integration | ✅ Native | ❌ Uses Anchor client |
| Ecosystem examples | Growing | Vast |
| Bundle size | ~20KB (tree-shaken) | ~200KB+ |

**Rule of thumb:** Use Kit for new projects. Use web3.js for existing codebases or when following tutorials that use it.

## Common Mistakes

1. **Not awaiting confirmation**: Transactions aren't instant — always confirm
2. **Using `finalized` for UX**: Use `confirmed` for UI (faster), `finalized` for critical checks
3. **Hardcoding blockhash**: Blockhashes expire in ~60s — always get fresh
4. **Forgetting compute budget**: Complex txs need explicit compute unit limits
5. **Wrong byte order for numbers**: Solana uses little-endian
6. **Not using `toBuffer()` for PDA seeds**: Seeds need raw bytes, not base58 strings
7. **Mixing Kit and web3.js**: Don't import from both in the same project — pick one
