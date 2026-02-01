# @solana/web3.js Patterns

Client-side Solana development with web3.js v1 and wallet-adapter.

## Core Imports

```typescript
import {
  Connection,
  PublicKey,
  Keypair,
  Transaction,
  SystemProgram,
  LAMPORTS_PER_SOL,
  sendAndConfirmTransaction,
  TransactionInstruction,
  ComputeBudgetProgram,
} from '@solana/web3.js';
```

## Connection

```typescript
// Devnet
const connection = new Connection('https://api.devnet.solana.com', 'confirmed');

// Mainnet (use a paid RPC for production)
const connection = new Connection('https://api.mainnet-beta.solana.com', 'confirmed');

// With custom commitment
const connection = new Connection(rpcUrl, {
  commitment: 'confirmed',
  confirmTransactionInitialTimeout: 60000,
});
```

## Keypairs

```typescript
// Generate new
const keypair = Keypair.generate();

// From secret key (Uint8Array or number[])
const keypair = Keypair.fromSecretKey(Uint8Array.from(secretKeyArray));

// From file (CLI wallet)
import fs from 'fs';
const secret = JSON.parse(fs.readFileSync('~/.config/solana/id.json', 'utf-8'));
const keypair = Keypair.fromSecretKey(Uint8Array.from(secret));
```

## Building Transactions

```typescript
// Simple SOL transfer
const tx = new Transaction().add(
  SystemProgram.transfer({
    fromPubkey: sender.publicKey,
    toPubkey: new PublicKey('...'),
    lamports: 0.1 * LAMPORTS_PER_SOL,
  })
);

// Send and confirm
const sig = await sendAndConfirmTransaction(connection, tx, [sender]);
```

### With Priority Fees

```typescript
const tx = new Transaction();

// Set compute unit limit
tx.add(
  ComputeBudgetProgram.setComputeUnitLimit({ units: 200_000 })
);

// Set priority fee (in micro-lamports per compute unit)
tx.add(
  ComputeBudgetProgram.setComputeUnitPrice({ microLamports: 50_000 })
);

// Add your actual instruction
tx.add(yourInstruction);
```

## PDA Derivation

```typescript
const [pda, bump] = PublicKey.findProgramAddressSync(
  [
    Buffer.from("vault"),
    userPublicKey.toBuffer(),
    mintPublicKey.toBuffer(),
  ],
  programId
);
```

## Reading Account Data

```typescript
// Get account info
const accountInfo = await connection.getAccountInfo(publicKey);
if (!accountInfo) throw new Error('Account not found');

// Get balance
const balance = await connection.getBalance(publicKey);
console.log(`Balance: ${balance / LAMPORTS_PER_SOL} SOL`);

// Get multiple accounts
const accounts = await connection.getMultipleAccountsInfo([key1, key2]);

// Deserialize with Borsh
import { deserialize } from 'borsh';

class CounterAccount {
  authority: Uint8Array;
  count: bigint;
  constructor(props: { authority: Uint8Array; count: bigint }) {
    this.authority = props.authority;
    this.count = props.count;
  }
}

const schema = new Map([
  [CounterAccount, { kind: 'struct', fields: [
    ['authority', [32]],
    ['count', 'u64'],
  ]}],
]);

const data = deserialize(schema, CounterAccount, accountInfo.data);
```

## Wallet Adapter Setup (React)

### Install

```bash
npm install @solana/wallet-adapter-base @solana/wallet-adapter-react \
  @solana/wallet-adapter-react-ui @solana/wallet-adapter-wallets @solana/web3.js
```

### Provider Setup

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
    console.log('Confirmed:', sig);
  };

  return (
    <div>
      <WalletMultiButton />
      {publicKey && <button onClick={handleClick}>Send 0.01 SOL</button>}
    </div>
  );
}
```

## Anchor Client

```typescript
import { Program, AnchorProvider, setProvider, BN } from '@coral-xyz/anchor';
import { IDL, MyProgram } from './idl';

// With wallet adapter
const provider = new AnchorProvider(connection, wallet, {
  commitment: 'confirmed',
});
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
console.log(account.name); // "my-name"

// Fetch all accounts of a type
const allAccounts = await program.account.myAccount.all();

// Filter accounts
const filtered = await program.account.myAccount.all([
  { memcmp: { offset: 8, bytes: wallet.publicKey.toBase58() } },
]);

// Listen to events
const listener = program.addEventListener('AccountCreated', (event) => {
  console.log('New account:', event.authority.toBase58());
});
// Remove listener
program.removeEventListener(listener);
```

## Versioned Transactions & Address Lookup Tables

```typescript
import {
  TransactionMessage,
  VersionedTransaction,
  AddressLookupTableProgram,
  AddressLookupTableAccount,
} from '@solana/web3.js';

// Build versioned transaction
const messageV0 = new TransactionMessage({
  payerKey: payer.publicKey,
  recentBlockhash: (await connection.getLatestBlockhash()).blockhash,
  instructions: [instruction1, instruction2],
}).compileToV0Message(lookupTableAccounts); // pass ALTs here

const tx = new VersionedTransaction(messageV0);
tx.sign([payer]);
const sig = await connection.sendTransaction(tx);

// Fetch a lookup table
const lookupTableAddress = new PublicKey('...');
const lookupTableAccount = await connection.getAddressLookupTable(lookupTableAddress);
const lookupTable = lookupTableAccount.value;
```

## Transaction Confirmation

```typescript
// Strategy 1: sendAndConfirmTransaction (simplest)
const sig = await sendAndConfirmTransaction(connection, tx, [signer]);

// Strategy 2: Manual confirmation with timeout
const sig = await connection.sendRawTransaction(tx.serialize());
const latestBlockhash = await connection.getLatestBlockhash();

const confirmation = await connection.confirmTransaction({
  signature: sig,
  blockhash: latestBlockhash.blockhash,
  lastValidBlockHeight: latestBlockhash.lastValidBlockHeight,
}, 'confirmed');

if (confirmation.value.err) {
  throw new Error(`Transaction failed: ${confirmation.value.err}`);
}

// Strategy 3: Polling (most reliable)
async function confirmWithPolling(sig: string, maxRetries = 30) {
  for (let i = 0; i < maxRetries; i++) {
    const status = await connection.getSignatureStatus(sig);
    if (status.value?.confirmationStatus === 'confirmed' ||
        status.value?.confirmationStatus === 'finalized') {
      return status;
    }
    await new Promise(r => setTimeout(r, 1000));
  }
  throw new Error('Transaction confirmation timeout');
}
```

## Common Patterns

### Get token accounts for a wallet

```typescript
import { TOKEN_PROGRAM_ID } from '@solana/spl-token';

const tokenAccounts = await connection.getTokenAccountsByOwner(
  walletPublicKey,
  { programId: TOKEN_PROGRAM_ID }
);
```

### Subscribe to account changes

```typescript
const subscriptionId = connection.onAccountChange(
  accountPublicKey,
  (accountInfo) => {
    console.log('Account changed:', accountInfo);
  },
  'confirmed'
);

// Cleanup
connection.removeAccountChangeListener(subscriptionId);
```

## Common Mistakes

1. **Not awaiting confirmation**: Transactions aren't instant — always confirm
2. **Using `finalized` for UX**: Use `confirmed` for UI updates (faster), `finalized` for critical checks
3. **Hardcoding blockhash**: Blockhashes expire in ~60s — always get a fresh one
4. **Not handling errors from `sendTransaction`**: It can throw or return errors in the confirmation
5. **Forgetting to add compute budget**: Complex txs need explicit compute unit limits
6. **Wrong byte order for numbers**: Solana uses little-endian — use `Buffer` methods or BN correctly
7. **Not using `toBuffer()` for PublicKey seeds**: PDA seeds need raw bytes, not base58 strings
