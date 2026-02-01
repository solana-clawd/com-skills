#!/bin/bash
set -e

AMOUNT="${1:-2}"
ADDRESS="${2:-$(solana address)}"

echo "📥 Requesting $AMOUNT SOL airdrop to $ADDRESS on devnet..."

# Ensure we're on devnet
solana config set --url devnet > /dev/null 2>&1

if solana airdrop "$AMOUNT" "$ADDRESS"; then
  echo "✅ Airdrop successful!"
  echo "💰 Balance: $(solana balance "$ADDRESS")"
else
  echo "⚠️  Airdrop failed (likely rate-limited)."
  echo ""
  echo "Alternatives:"
  echo "  1. Web faucet: https://faucet.solana.com"
  echo "  2. Wait a few minutes and try again"
  echo "  3. Use a different wallet address"
fi
