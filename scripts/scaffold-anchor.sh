#!/bin/bash
set -e

PROJECT_NAME="${1:?Usage: ./scaffold-anchor.sh <project-name>}"

echo "🔧 Scaffolding Anchor project: $PROJECT_NAME"

# Initialize Anchor project
anchor init "$PROJECT_NAME"
cd "$PROJECT_NAME"

# Get program ID
PROGRAM_ID=$(solana address -k "target/deploy/${PROJECT_NAME//-/_}-keypair.json" 2>/dev/null || echo "NOT_YET_GENERATED")

# Create frontend directory
mkdir -p app/src

# Create package.json
cat > app/package.json << 'APPEOF'
{
  "name": "app",
  "private": true,
  "version": "0.1.0",
  "type": "module",
  "scripts": {
    "dev": "vite",
    "build": "tsc && vite build",
    "preview": "vite preview"
  },
  "dependencies": {
    "@coral-xyz/anchor": "^0.30.1",
    "@solana/wallet-adapter-base": "^0.9.23",
    "@solana/wallet-adapter-react": "^0.15.35",
    "@solana/wallet-adapter-react-ui": "^0.9.35",
    "@solana/wallet-adapter-wallets": "^0.19.32",
    "@solana/web3.js": "^1.95.0",
    "react": "^18.3.1",
    "react-dom": "^18.3.1"
  },
  "devDependencies": {
    "@types/react": "^18.3.3",
    "@types/react-dom": "^18.3.0",
    "@vitejs/plugin-react": "^4.3.1",
    "autoprefixer": "^10.4.19",
    "postcss": "^8.4.39",
    "tailwindcss": "^3.4.6",
    "typescript": "^5.5.3",
    "vite": "^5.3.4"
  }
}
APPEOF

# Create vite.config.ts
cat > app/vite.config.ts << 'VEOF'
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  define: {
    'process.env': {},
    global: 'globalThis',
  },
  resolve: {
    alias: { buffer: 'buffer' },
  },
});
VEOF

# Create tailwind config
cat > app/tailwind.config.js << 'TWEOF'
/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  theme: { extend: {} },
  plugins: [],
};
TWEOF

cat > app/postcss.config.js << 'PCEOF'
export default {
  plugins: { tailwindcss: {}, autoprefixer: {} },
};
PCEOF

# Create index.html
cat > app/index.html << 'HTMLEOF'
<!doctype html>
<html lang="en" class="dark">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Solana dApp</title>
  </head>
  <body class="bg-gray-900 text-white">
    <div id="root"></div>
    <script type="module" src="/src/main.tsx"></script>
  </body>
</html>
HTMLEOF

# Create main.tsx
cat > app/src/main.tsx << 'MAINEOF'
import React from 'react';
import ReactDOM from 'react-dom/client';
import App from './App';
import './index.css';

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>
);
MAINEOF

# Create index.css
cat > app/src/index.css << 'CSSEOF'
@tailwind base;
@tailwind components;
@tailwind utilities;
CSSEOF

# Create App.tsx
cat > app/src/App.tsx << 'APPTSXEOF'
import React, { useMemo } from 'react';
import { ConnectionProvider, WalletProvider, useWallet } from '@solana/wallet-adapter-react';
import { WalletModalProvider, WalletMultiButton } from '@solana/wallet-adapter-react-ui';
import { PhantomWalletAdapter, SolflareWalletAdapter } from '@solana/wallet-adapter-wallets';
import '@solana/wallet-adapter-react-ui/styles.css';

const ENDPOINT = 'https://api.devnet.solana.com';

function Content() {
  const { publicKey } = useWallet();
  return (
    <div className="min-h-screen flex flex-col items-center justify-center gap-4">
      <h1 className="text-4xl font-bold">Solana dApp</h1>
      <WalletMultiButton />
      {publicKey && <p className="text-gray-400">Connected: {publicKey.toBase58()}</p>}
    </div>
  );
}

export default function App() {
  const wallets = useMemo(() => [new PhantomWalletAdapter(), new SolflareWalletAdapter()], []);
  return (
    <ConnectionProvider endpoint={ENDPOINT}>
      <WalletProvider wallets={wallets} autoConnect>
        <WalletModalProvider>
          <Content />
        </WalletModalProvider>
      </WalletProvider>
    </ConnectionProvider>
  );
}
APPTSXEOF

# Create tsconfig.json
cat > app/tsconfig.json << 'TSEOF'
{
  "compilerOptions": {
    "target": "ES2020",
    "useDefineForClassFields": true,
    "lib": ["ES2020", "DOM", "DOM.Iterable"],
    "module": "ESNext",
    "skipLibCheck": true,
    "moduleResolution": "bundler",
    "allowImportingTsExtensions": true,
    "resolveJsonModule": true,
    "isolatedModules": true,
    "noEmit": true,
    "jsx": "react-jsx",
    "strict": true
  },
  "include": ["src"]
}
TSEOF

# Update .gitignore
cat >> .gitignore << 'GIEOF'

# Frontend
app/node_modules/
app/dist/
GIEOF

# Configure Anchor.toml for devnet
sed -i 's/cluster = "Localnet"/cluster = "Devnet"/' Anchor.toml 2>/dev/null || true

echo ""
echo "✅ Project scaffolded: $PROJECT_NAME"
echo ""
echo "Next steps:"
echo "  cd $PROJECT_NAME"
echo "  anchor build"
echo "  anchor test"
echo "  cd app && npm install && npm run dev"
echo ""
echo "Deploy to devnet:"
echo "  solana config set --url devnet"
echo "  solana airdrop 2"
echo "  anchor deploy"
