#!/bin/bash
set -e

PROGRAM_ID="${1:?Usage: ./verify-program.sh <PROGRAM_ID> [cluster]}"
CLUSTER="${2:-devnet}"

echo "🔍 Verifying program: $PROGRAM_ID on $CLUSTER"

solana config set --url "$CLUSTER" > /dev/null 2>&1

# Check if program exists
echo ""
echo "=== Program Info ==="
if ! solana program show "$PROGRAM_ID" 2>/dev/null; then
  echo "❌ Program not found on $CLUSTER"
  exit 1
fi

# Check account
echo ""
echo "=== Account Info ==="
solana account "$PROGRAM_ID" 2>/dev/null || true

# Try Anchor verify if Anchor.toml exists
if [ -f "Anchor.toml" ]; then
  echo ""
  echo "=== Anchor Verification ==="
  echo "Running: anchor verify $PROGRAM_ID"
  anchor verify "$PROGRAM_ID" 2>/dev/null && echo "✅ Verified!" || echo "⚠️  Anchor verify failed or not available"

  # Check IDL
  echo ""
  echo "=== IDL Check ==="
  anchor idl fetch "$PROGRAM_ID" 2>/dev/null && echo "✅ IDL found on-chain" || echo "⚠️  No IDL published"
fi

echo ""
echo "🔗 Explorer: https://explorer.solana.com/address/${PROGRAM_ID}?cluster=$CLUSTER"
