#!/bin/bash
set -e

PROJECT_NAME="${1:?Usage: ./scaffold-anchor.sh <project-name> [template]}"
TEMPLATE="${2:-}"

echo "🔧 Scaffolding Solana project: $PROJECT_NAME"

if [ -n "$TEMPLATE" ]; then
  echo "📦 Using template: $TEMPLATE"
  npx create-solana-dapp@latest "$PROJECT_NAME" -t "solana-foundation/templates/$TEMPLATE"
elif command -v npx &> /dev/null; then
  echo ""
  echo "Available templates (recommended):"
  echo "  kit/nextjs-anchor       — Next.js + @solana/kit + Anchor (RECOMMENDED)"
  echo "  kit/react-vite-anchor   — React Vite + @solana/kit + Anchor"
  echo "  kit/nextjs              — Next.js + @solana/kit (no program)"
  echo "  kit/react-vite          — React Vite + @solana/kit (no program)"
  echo ""
  echo "Using default: kit/nextjs-anchor"
  npx create-solana-dapp@latest "$PROJECT_NAME" -t solana-foundation/templates/kit/nextjs-anchor
else
  echo "npx not found. Falling back to anchor init..."
  anchor init "$PROJECT_NAME"
fi

cd "$PROJECT_NAME"

# Configure for devnet
if [ -f "Anchor.toml" ]; then
  sed -i 's/cluster = "Localnet"/cluster = "Devnet"/' Anchor.toml 2>/dev/null || true
fi

echo ""
echo "✅ Project scaffolded: $PROJECT_NAME"
echo ""
echo "Next steps:"
echo "  cd $PROJECT_NAME"
if [ -f "package.json" ]; then
  echo "  npm install"
  echo "  npm run dev          # start frontend"
fi
if [ -f "Anchor.toml" ]; then
  echo "  anchor build         # build program"
  echo "  anchor test          # run tests"
  echo "  anchor deploy        # deploy to devnet"
fi
echo ""
echo "Get devnet SOL:"
echo "  solana config set --url devnet"
echo "  solana airdrop 2"
