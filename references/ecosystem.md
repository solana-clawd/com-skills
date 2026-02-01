# Solana Ecosystem

Key protocols, APIs, and tools for building on Solana.

## Jupiter — Swap Aggregation

The dominant DEX aggregator. Finds best swap routes across all Solana DEXes.

### Swap API

```typescript
// Get quote
const quoteResponse = await fetch(
  `https://quote-api.jup.ag/v6/quote?` +
  `inputMint=So11111111111111111111111111111111111111112` +  // SOL
  `&outputMint=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v` + // USDC
  `&amount=1000000000` +  // 1 SOL in lamports
  `&slippageBps=50`       // 0.5% slippage
).then(r => r.json());

// Get swap transaction
const swapResponse = await fetch('https://quote-api.jup.ag/v6/swap', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    quoteResponse,
    userPublicKey: wallet.publicKey.toBase58(),
    wrapAndUnwrapSol: true,
  }),
}).then(r => r.json());

// Deserialize and sign
const tx = VersionedTransaction.deserialize(
  Buffer.from(swapResponse.swapTransaction, 'base64')
);
tx.sign([wallet]);
const sig = await connection.sendRawTransaction(tx.serialize());
```

### Jupiter Ultra API (Gasless Swaps)

```typescript
// Get order
const orderResponse = await fetch(
  'https://lite-api.jup.ag/ultra/v1/order', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    inputMint: 'So11111111111111111111111111111111111111112',
    outputMint: 'EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v',
    amount: 1000000000,
    taker: wallet.publicKey.toBase58(),
  }),
}).then(r => r.json());

// Sign the transaction
const tx = VersionedTransaction.deserialize(
  Buffer.from(orderResponse.transaction, 'base64')
);
tx.sign([wallet]);

// Execute
const executeResponse = await fetch(
  'https://lite-api.jup.ag/ultra/v1/execute', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    signedTransaction: Buffer.from(tx.serialize()).toString('base64'),
    requestId: orderResponse.requestId,
  }),
}).then(r => r.json());
```

### DCA (Dollar Cost Average)

```typescript
// Jupiter DCA program
const dcaResponse = await fetch('https://dca-api.jup.ag/dca/create', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    userPublicKey: wallet.publicKey.toBase58(),
    inputMint: 'EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v', // USDC
    outputMint: 'So11111111111111111111111111111111111111112',     // SOL
    totalInAmount: 100_000_000,   // 100 USDC
    inAmountPerCycle: 10_000_000, // 10 USDC per cycle
    cycleSecondsApart: 86400,     // Daily
    minOutAmountPerCycle: null,
    maxOutAmountPerCycle: null,
  }),
}).then(r => r.json());
```

## Helius — RPC & Data

Premium RPC, DAS API, webhooks, and enhanced transaction data.

### DAS API (Digital Asset Standard)

```typescript
const HELIUS_URL = `https://mainnet.helius-rpc.com/?api-key=${HELIUS_API_KEY}`;

// Get assets by owner (NFTs, cNFTs, tokens)
const assets = await fetch(HELIUS_URL, {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    jsonrpc: '2.0',
    id: 'das-req',
    method: 'getAssetsByOwner',
    params: { ownerAddress: walletAddress, page: 1, limit: 100 },
  }),
}).then(r => r.json());

// Get single asset
const asset = await fetch(HELIUS_URL, {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    jsonrpc: '2.0',
    id: 'das-req',
    method: 'getAsset',
    params: { id: assetId },
  }),
}).then(r => r.json());

// Search assets
const searchResult = await fetch(HELIUS_URL, {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    jsonrpc: '2.0',
    id: 'das-req',
    method: 'searchAssets',
    params: {
      ownerAddress: walletAddress,
      grouping: ['collection', collectionAddress],
      page: 1,
    },
  }),
}).then(r => r.json());
```

### Webhooks

```typescript
// Create webhook (REST API)
const webhook = await fetch('https://api.helius.xyz/v0/webhooks?api-key=YOUR_KEY', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    webhookURL: 'https://yourapp.com/webhook',
    transactionTypes: ['NFT_SALE', 'TOKEN_TRANSFER'],
    accountAddresses: ['ProgramIdOrAccountToWatch...'],
    webhookType: 'enhanced',
  }),
}).then(r => r.json());
```

### Enhanced Transactions

```typescript
// Parse transaction history
const txns = await fetch(
  `https://api.helius.xyz/v0/addresses/${address}/transactions?api-key=${HELIUS_API_KEY}&type=SWAP`
).then(r => r.json());
// Returns human-readable parsed transactions
```

## Jito — MEV & Bundles

Transaction bundles for atomic execution and MEV protection.

### Send Bundle

```typescript
import { searcherClient } from 'jito-ts/dist/sdk/block-engine/searcher';
import { Bundle } from 'jito-ts/dist/sdk/block-engine/types';

// Connect to block engine
const client = searcherClient('https://mainnet.block-engine.jito.wtf');

// Create bundle (up to 5 transactions, executed atomically)
const bundle = new Bundle([tx1, tx2], 5);

// Add tip (required — goes to Jito validators)
bundle.addTipTx(
  payer,
  tipLamports,  // e.g., 10000 (0.00001 SOL)
  tipAccount,   // Jito tip account
  blockhash,
);

// Send
const bundleId = await client.sendBundle(bundle);
```

### Jito Tip Accounts

```typescript
// Get tip accounts (rotate these)
const tipAccounts = [
  '96gYZGLnJYVFmbjzopPSU6QiEV5fGqZNyN9nmNhvrZU5',
  'HFqU5x63VTqvQss8hp11i4bVqkfRtQ7NmXwkiNPLYdGc',
  'Cw8CFyM9FkoMi7K7Crf6HNQqf4uEMzpKw6QNghXLvLkY',
  'ADaUMid9yfUytqMBgopwjb2DTLSLONkzNM9InNr7SpOB',
  'DfXygSm4jCyNCybVYYK6DwvWqjKee8pbDmJGcLWNDXjh',
  'ADuUkR4vqLUMWXxW9gh6D6L8pMSawimctcNZ5pGwDcEt',
  'DttWaMuVvTiduZRnguLF7jNxTgiMBZ1hyAumKUiL2KRL',
  '3AVi9Tg9Uo68tJfuvoKvqKNWKkC5wPdSSdeBnizKZ6jT',
];
```

## Pyth — Oracle Price Feeds

Real-time price data for DeFi.

```typescript
import { PriceServiceConnection } from '@pythnetwork/price-service-client';

const priceService = new PriceServiceConnection('https://hermes.pyth.network');

// Get price
const priceFeeds = await priceService.getLatestPriceFeeds([
  '0xff61491a931112ddf1bd8147cd1b641375f79f5825126d665480874634fd0ace', // ETH/USD
  '0xef0d8b6fda2ceba41da15d4095d1da392a0d2f8ed0c6c7bc0f4cfac8c280b56d', // SOL/USD
]);

const ethPrice = priceFeeds[0].getPriceNoOlderThan(60);
console.log(`ETH: $${ethPrice.price * 10 ** ethPrice.expo}`);
```

Feed IDs: https://pyth.network/developers/price-feed-ids

## Switchboard — Oracle & VRF

```typescript
import { SwitchboardProgram, AggregatorAccount } from '@switchboard-xyz/solana.js';

const program = await SwitchboardProgram.load(connection);
const aggregator = new AggregatorAccount(program, feedPubkey);
const result = await aggregator.fetchLatestValue();
console.log(`Price: ${result}`);
```

## Metaplex — NFTs & Tokens

See [nfts.md](nfts.md) and [tokens.md](tokens.md).

- **Core**: Simple single-account NFTs with plugins
- **Token Metadata**: Legacy NFT standard (still widely used)
- **Bubblegum**: Compressed NFTs
- **Candy Machine**: NFT launch tool
- **Umi**: Framework for Metaplex operations

## Raydium — AMM

```typescript
// Use Raydium SDK for swaps and LP
import { Raydium } from '@raydium-io/raydium-sdk-v2';

const raydium = await Raydium.load({
  connection,
  owner: wallet,
  cluster: 'mainnet',
});

// Swap
const { execute } = await raydium.liquidity.swap({
  poolInfo,
  amountIn: new BN(1000000),
  amountOutMin: new BN(900000),
  fixedSide: 'in',
});
const txId = await execute();
```

## Squads — Multisig

```typescript
import Squads from '@sqds/multisig';

// Create multisig
const multisigPda = Squads.getMultisigPda({
  createKey: createKeypair.publicKey,
})[0];

await Squads.multisig.create({
  createKey: createKeypair,
  creator: wallet,
  multisigPda,
  configAuthority: null,
  threshold: 2,
  members: [
    { key: member1.publicKey, permissions: Squads.types.Permissions.all() },
    { key: member2.publicKey, permissions: Squads.types.Permissions.all() },
  ],
  timeLock: 0,
});
```

## Key Protocol Addresses

| Protocol | Program ID |
|----------|-----------|
| Token Program | `TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA` |
| Token-2022 | `TokenzQdBNbLqP5VEhdkAS6EPFLC1PHnBqCXEpPxuEb` |
| Associated Token | `ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL` |
| System Program | `11111111111111111111111111111111` |
| Metaplex Token Metadata | `metaqbxxUerdq28cj1RbAWkYQm3ybzjb6a8bt518x1s` |
| Metaplex Core | `CoREENxT6tW1HoK8ypY1SxRMZTcVPm7R94rH4PZNhX7d` |
| Jupiter v6 | `JUP6LkbZbjS1jKKwapdHNy74zcZ3tLUZoi5QNyVTaV4` |
| Pyth Oracle | `pythWSnswVUd12oZpeFP8e9CVaEqJg25g1Vtc2biRsT` |

## Common Mistakes

1. **Using public RPC on mainnet**: Rate-limited, unreliable. Use Helius, QuickNode, Triton, etc.
2. **Not adding Jito tips**: Bundles without tips get deprioritized
3. **Stale Pyth prices**: Always check `maxAge` — stale prices cause bad trades
4. **Jupiter slippage**: Too low = failed txs, too high = sandwiched. 0.5-1% for majors.
5. **Missing DAS for cNFTs**: Standard RPC can't read compressed NFT data
6. **Wrong program IDs**: Double-check mainnet vs devnet program addresses
