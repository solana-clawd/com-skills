# NFT Development on Solana

Metaplex Token Metadata, Metaplex Core, compressed NFTs with Bubblegum.

## Metaplex Core (Recommended for New Projects)

Simpler, cheaper, single-account NFTs. No separate metadata/edition accounts.

### Install

```bash
npm install @metaplex-foundation/mpl-core @metaplex-foundation/umi-bundle-defaults
```

### Setup Umi

```typescript
import { createUmi } from '@metaplex-foundation/umi-bundle-defaults';
import { mplCore } from '@metaplex-foundation/mpl-core';
import { keypairIdentity } from '@metaplex-foundation/umi';

const umi = createUmi('https://api.devnet.solana.com')
  .use(mplCore());

// With keypair
const keypair = umi.eddsa.createKeypairFromSecretKey(secretKey);
umi.use(keypairIdentity(keypair));

// With wallet adapter
import { walletAdapterIdentity } from '@metaplex-foundation/umi-signer-wallet-adapters';
umi.use(walletAdapterIdentity(wallet));
```

### Create Collection

```typescript
import { createCollection, generateSigner } from '@metaplex-foundation/mpl-core';

const collection = generateSigner(umi);

await createCollection(umi, {
  collection,
  name: 'My Collection',
  uri: 'https://arweave.net/collection-metadata.json',
}).sendAndConfirm(umi);
```

### Mint NFT into Collection

```typescript
import { create } from '@metaplex-foundation/mpl-core';

const asset = generateSigner(umi);

await create(umi, {
  asset,
  name: 'My NFT #1',
  uri: 'https://arweave.net/nft-metadata.json',
  collection: collection.publicKey,
}).sendAndConfirm(umi);
```

### Transfer

```typescript
import { transfer } from '@metaplex-foundation/mpl-core';

await transfer(umi, {
  asset: assetPublicKey,
  newOwner: recipientPublicKey,
  collection: collectionPublicKey,
}).sendAndConfirm(umi);
```

### Fetch Assets

```typescript
import { fetchAsset, fetchCollection, fetchAssetsByOwner } from '@metaplex-foundation/mpl-core';

const asset = await fetchAsset(umi, assetPublicKey);
const collection = await fetchCollection(umi, collectionPublicKey);
const myAssets = await fetchAssetsByOwner(umi, ownerPublicKey);
```

### Plugins (Royalties, Freeze, Burns, etc.)

```typescript
import { create, ruleSet } from '@metaplex-foundation/mpl-core';

await create(umi, {
  asset,
  name: 'My NFT',
  uri: 'https://...',
  plugins: [
    {
      type: 'Royalties',
      basisPoints: 500, // 5%
      creators: [{ address: creatorPubkey, percentage: 100 }],
      ruleSet: ruleSet('None'),
    },
    {
      type: 'FreezeDelegate',
      frozen: false,
      authority: { type: 'UpdateAuthority' },
    },
  ],
}).sendAndConfirm(umi);
```

## Metaplex Token Metadata (Legacy)

Still widely used. NFT = Mint + Metadata + MasterEdition accounts.

### Create NFT

```typescript
import { createNft } from '@metaplex-foundation/mpl-token-metadata';

const mint = generateSigner(umi);

await createNft(umi, {
  mint,
  name: 'My NFT',
  symbol: 'MNFT',
  uri: 'https://arweave.net/metadata.json',
  sellerFeeBasisPoints: percentAmount(5), // 5% royalty
  collection: { key: collectionMint, verified: false },
  creators: [
    { address: umi.identity.publicKey, share: 100, verified: true },
  ],
}).sendAndConfirm(umi);
```

### Verify Collection

```typescript
import { verifyCollectionV1 } from '@metaplex-foundation/mpl-token-metadata';

await verifyCollectionV1(umi, {
  metadata: findMetadataPda(umi, { mint: nftMint }),
  collectionMint: collectionMint,
  authority: collectionAuthority,
}).sendAndConfirm(umi);
```

### Metadata JSON Standard

Host on Arweave, IPFS, or any URL:

```json
{
  "name": "My NFT #1",
  "symbol": "MNFT",
  "description": "A beautiful NFT",
  "image": "https://arweave.net/image.png",
  "animation_url": "https://arweave.net/video.mp4",
  "external_url": "https://mysite.com",
  "attributes": [
    { "trait_type": "Background", "value": "Blue" },
    { "trait_type": "Rarity", "value": "Legendary" }
  ],
  "properties": {
    "files": [
      { "uri": "https://arweave.net/image.png", "type": "image/png" }
    ],
    "category": "image",
    "creators": [
      { "address": "...", "share": 100 }
    ]
  }
}
```

## Compressed NFTs (cNFTs)

Millions of NFTs for pennies using Merkle trees. State stored off-chain via DAS API.

### Create Merkle Tree

```typescript
import { createTree } from '@metaplex-foundation/mpl-bubblegum';

const merkleTree = generateSigner(umi);

// maxDepth=14, maxBufferSize=64 → supports 16,384 NFTs
await createTree(umi, {
  merkleTree,
  maxDepth: 14,
  maxBufferSize: 64,
}).sendAndConfirm(umi);
```

**Tree sizing:**

| maxDepth | Max NFTs | Approx Cost |
|----------|----------|-------------|
| 14 | 16,384 | ~1.5 SOL |
| 20 | 1,048,576 | ~10 SOL |
| 24 | 16,777,216 | ~80 SOL |
| 30 | 1,073,741,824 | ~2,500 SOL |

### Mint cNFT

```typescript
import { mintV1 } from '@metaplex-foundation/mpl-bubblegum';

await mintV1(umi, {
  leafOwner: recipientPubkey,
  merkleTree: merkleTree.publicKey,
  metadata: {
    name: 'cNFT #1',
    uri: 'https://arweave.net/metadata.json',
    sellerFeeBasisPoints: 500,
    collection: { key: collectionMint, verified: false },
    creators: [
      { address: umi.identity.publicKey, share: 100, verified: true },
    ],
  },
}).sendAndConfirm(umi);
```

### Read cNFTs via DAS API

cNFTs don't have on-chain accounts — use Helius or other DAS providers:

```typescript
// Get assets by owner
const response = await fetch('https://mainnet.helius-rpc.com/?api-key=YOUR_KEY', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    jsonrpc: '2.0',
    id: 'my-id',
    method: 'getAssetsByOwner',
    params: {
      ownerAddress: walletAddress,
      page: 1,
      limit: 100,
    },
  }),
});

const { result } = await response.json();
// result.items contains all NFTs (compressed and regular)
```

### Transfer cNFT

```typescript
import { transfer } from '@metaplex-foundation/mpl-bubblegum';
import { getAssetWithProof } from '@metaplex-foundation/mpl-bubblegum';

const assetWithProof = await getAssetWithProof(umi, assetId, {
  truncateCanopy: true,
});

await transfer(umi, {
  ...assetWithProof,
  leafOwner: currentOwner,
  newLeafOwner: newOwner,
}).sendAndConfirm(umi);
```

## Batch Minting Pattern

```typescript
// Mint many NFTs efficiently
const batchSize = 5; // NFTs per transaction (limited by tx size)
const items = [/* array of metadata */];

for (let i = 0; i < items.length; i += batchSize) {
  const batch = items.slice(i, i + batchSize);
  const builder = batch.reduce(
    (b, item) => b.add(
      mintV1(umi, {
        leafOwner: recipient,
        merkleTree: merkleTree.publicKey,
        metadata: item,
      })
    ),
    transactionBuilder()
  );
  await builder.sendAndConfirm(umi);
}
```

## Common Mistakes

1. **Core vs Token Metadata**: Use Core for new projects — simpler, cheaper, one account per NFT
2. **cNFT tree sizing**: Undersizing the tree is irreversible — estimate max supply generously
3. **DAS API required for cNFTs**: Can't read cNFT data on-chain — must use DAS
4. **Collection verification**: Collection must be verified via the collection authority
5. **Metadata immutability**: Setting `isMutable: false` is permanent
6. **Missing Umi plugins**: Must `.use(mplCore())` or `.use(mplTokenMetadata())` before operations
7. **Royalty enforcement**: Only enforced on supporting marketplaces — consider using Core with plugins
