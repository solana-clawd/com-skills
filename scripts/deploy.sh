#!/bin/bash
set -e

NETWORK="${1:-devnet}"

case "$NETWORK" in
  devnet)
    RPC_URL="https://api.devnet.solana.com"
    ;;
  mainnet|mainnet-beta)
    RPC_URL="https://api.mainnet-beta.solana.com"
    NETWORK="mainnet-beta"
    ;;
  *)
    echo "Usage: ./deploy.sh [devnet|mainnet]"
    exit 1
    ;;
esac

echo "🚀 Deploying to $NETWORK ($RPC_URL)"

# Set Solana config
solana config set --url "$RPC_URL"

# Check balance
BALANCE=$(solana balance | grep -oP '[\d.]+')
echo "💰 Current balance: $BALANCE SOL"

# Airdrop on devnet if low
if [ "$NETWORK" = "devnet" ]; then
  if (( $(echo "$BALANCE < 2" | bc -l 2>/dev/null || echo 1) )); then
    echo "📥 Airdropping 2 SOL on devnet..."
    solana airdrop 2 || echo "⚠️  Airdrop failed (rate limited). Try https://faucet.solana.com"
  fi
fi

# Detect project type and build
if [ -f "Anchor.toml" ]; then
  echo "⚙️  Building Anchor project..."
  anchor build

  echo "📡 Deploying..."
  anchor deploy --provider.cluster "$NETWORK"

  # Extract program ID
  PROGRAM_NAME=$(ls target/deploy/*.so 2>/dev/null | head -1 | sed 's|target/deploy/||;s|\.so||')
  if [ -n "$PROGRAM_NAME" ]; then
    PROGRAM_ID=$(solana address -k "target/deploy/${PROGRAM_NAME}-keypair.json" 2>/dev/null || echo "unknown")
    echo ""
    echo "✅ Deployed! Program ID: $PROGRAM_ID"
    echo "🔍 Explorer: https://explorer.solana.com/address/${PROGRAM_ID}?cluster=$NETWORK"
  fi
elif [ -f "Cargo.toml" ]; then
  echo "⚙️  Building native program..."
  cargo build-sbf

  SO_FILE=$(ls target/deploy/*.so 2>/dev/null | head -1)
  if [ -z "$SO_FILE" ]; then
    echo "❌ No .so file found in target/deploy/"
    exit 1
  fi

  echo "📡 Deploying $SO_FILE..."
  KEYPAIR="${SO_FILE%.so}-keypair.json"
  if [ -f "$KEYPAIR" ]; then
    solana program deploy "$SO_FILE" --program-id "$KEYPAIR"
  else
    solana program deploy "$SO_FILE"
  fi

  PROGRAM_ID=$(solana address -k "$KEYPAIR" 2>/dev/null || echo "see output above")
  echo ""
  echo "✅ Deployed! Program ID: $PROGRAM_ID"
  echo "🔍 Explorer: https://explorer.solana.com/address/${PROGRAM_ID}?cluster=$NETWORK"
else
  echo "❌ No Anchor.toml or Cargo.toml found. Are you in a Solana project directory?"
  exit 1
fi
