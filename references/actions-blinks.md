# Solana Actions & Blinks

API endpoints that return signable transactions, shareable as Blockchain Links.

## What Are Actions?

An Action is an HTTP API that returns a Solana transaction for a user to sign. Any app can serve Actions.

Flow: Client → GET metadata → POST with user's pubkey → receive transaction → user signs → submit

## Actions Spec

### GET: Action Metadata

```
GET https://yourapp.com/api/actions/donate
```

Response:
```json
{
  "type": "action",
  "icon": "https://yourapp.com/icon.png",
  "title": "Donate to Project",
  "description": "Support this open-source project",
  "label": "Donate",
  "links": {
    "actions": [
      {
        "label": "Donate 0.1 SOL",
        "href": "/api/actions/donate?amount=0.1"
      },
      {
        "label": "Donate 1 SOL",
        "href": "/api/actions/donate?amount=1"
      },
      {
        "label": "Custom Amount",
        "href": "/api/actions/donate?amount={amount}",
        "parameters": [
          {
            "name": "amount",
            "label": "Amount in SOL",
            "required": true
          }
        ]
      }
    ]
  }
}
```

### POST: Get Transaction

```
POST https://yourapp.com/api/actions/donate?amount=1
Content-Type: application/json

{
  "account": "UserPublicKeyBase58..."
}
```

Response:
```json
{
  "transaction": "base64-encoded-serialized-transaction...",
  "message": "Donating 1 SOL to Project"
}
```

## Building an Actions Server (Express)

```typescript
import express from 'express';
import {
  Connection,
  PublicKey,
  Transaction,
  SystemProgram,
  LAMPORTS_PER_SOL,
} from '@solana/web3.js';

const app = express();
app.use(express.json());

const connection = new Connection('https://api.mainnet-beta.solana.com');
const RECIPIENT = new PublicKey('YourWalletAddressHere...');

// CORS headers required for Actions
const ACTIONS_CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET,POST,OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type,Authorization,Accept,Accept-Encoding',
  'Access-Control-Expose-Headers': 'X-Action-Version,X-Blockchain-Ids',
  'X-Action-Version': '2.4',
  'X-Blockchain-Ids': 'solana:5eykt4UsFv8P8NJdTREpY1vzqKqZKvdp', // mainnet
};

app.options('/api/actions/*', (req, res) => {
  res.set(ACTIONS_CORS_HEADERS).sendStatus(200);
});

// GET: Return metadata
app.get('/api/actions/donate', (req, res) => {
  res.set(ACTIONS_CORS_HEADERS).json({
    type: 'action',
    icon: 'https://yourapp.com/icon.png',
    title: 'Donate SOL',
    description: 'Send SOL to support the project',
    label: 'Donate',
    links: {
      actions: [
        { label: 'Donate 0.1 SOL', href: '/api/actions/donate?amount=0.1' },
        { label: 'Donate 1 SOL', href: '/api/actions/donate?amount=1' },
        {
          label: 'Custom',
          href: '/api/actions/donate?amount={amount}',
          parameters: [{ name: 'amount', label: 'SOL amount', required: true }],
        },
      ],
    },
  });
});

// POST: Build and return transaction
app.post('/api/actions/donate', async (req, res) => {
  try {
    const { account } = req.body;
    const amount = parseFloat(req.query.amount as string);

    if (!account || !amount || amount <= 0) {
      return res.status(400).json({ message: 'Invalid request' });
    }

    const sender = new PublicKey(account);
    const tx = new Transaction().add(
      SystemProgram.transfer({
        fromPubkey: sender,
        toPubkey: RECIPIENT,
        lamports: Math.floor(amount * LAMPORTS_PER_SOL),
      })
    );

    tx.recentBlockhash = (await connection.getLatestBlockhash()).blockhash;
    tx.feePayer = sender;

    const serialized = tx.serialize({
      requireAllSignatures: false,
      verifySignatures: false,
    });

    res.set(ACTIONS_CORS_HEADERS).json({
      transaction: serialized.toString('base64'),
      message: `Donating ${amount} SOL`,
    });
  } catch (error) {
    res.status(500).json({ message: 'Failed to create transaction' });
  }
});

app.listen(3000);
```

## actions.json

Host at your domain root to register supported actions:

```json
// https://yourapp.com/actions.json
{
  "rules": [
    {
      "pathPattern": "/api/actions/**",
      "apiPath": "/api/actions/**"
    }
  ]
}
```

## Blinks (Blockchain Links)

Blinks are URLs that unfurl into interactive Action cards in supported clients (X/Twitter, Discord, wallets).

Format: `https://dial.to/?action=solana-action:https://yourapp.com/api/actions/donate`

### Creating a Blink

```typescript
const actionUrl = 'https://yourapp.com/api/actions/donate';
const blinkUrl = `https://dial.to/?action=solana-action:${encodeURIComponent(actionUrl)}`;
// Share this URL — it unfurls into an interactive card
```

## Advanced: Multi-Step Actions (Chaining)

Actions can chain by returning `links.next` in the POST response:

```json
{
  "transaction": "base64...",
  "message": "Step 1 complete",
  "links": {
    "next": {
      "type": "post",
      "href": "/api/actions/donate/confirm"
    }
  }
}
```

## Voting Action Example

```typescript
app.get('/api/actions/vote', (req, res) => {
  res.set(ACTIONS_CORS_HEADERS).json({
    type: 'action',
    icon: 'https://yourapp.com/vote-icon.png',
    title: 'Vote on Proposal #42',
    description: 'Should we increase staking rewards?',
    label: 'Vote',
    links: {
      actions: [
        { label: '👍 Yes', href: '/api/actions/vote?choice=yes&proposal=42' },
        { label: '👎 No', href: '/api/actions/vote?choice=no&proposal=42' },
        { label: '🤷 Abstain', href: '/api/actions/vote?choice=abstain&proposal=42' },
      ],
    },
  });
});
```

## NFT Mint Action Example

```typescript
app.post('/api/actions/mint', async (req, res) => {
  const { account } = req.body;
  const sender = new PublicKey(account);

  // Build mint transaction (using Metaplex or your program)
  const tx = new Transaction();
  // ... add mint instructions ...

  tx.recentBlockhash = (await connection.getLatestBlockhash()).blockhash;
  tx.feePayer = sender;

  res.set(ACTIONS_CORS_HEADERS).json({
    transaction: tx.serialize({ requireAllSignatures: false }).toString('base64'),
    message: 'Minting your NFT!',
  });
});
```

## Common Mistakes

1. **Missing CORS headers**: Actions MUST return proper CORS headers on all responses including OPTIONS
2. **Missing `X-Action-Version` header**: Required for clients to know which spec version
3. **Setting feePayer wrong**: Must be the user's account (from POST body), not your server
4. **Signing the transaction server-side**: Don't sign — the user signs client-side
5. **Stale blockhash**: Get a fresh blockhash for each POST request
6. **Not serializing with `requireAllSignatures: false`**: Transaction isn't signed yet
7. **Missing actions.json**: Required for Blink unfurling on social platforms
8. **Not URL-encoding the action URL in Blinks**: Use `encodeURIComponent`
