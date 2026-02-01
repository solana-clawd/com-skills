# Anchor Framework

Anchor 0.30+ patterns for Solana program development.

## Program Structure

```rust
use anchor_lang::prelude::*;

declare_id!("11111111111111111111111111111111");

#[program]
pub mod my_program {
    use super::*;

    pub fn initialize(ctx: Context<Initialize>, name: String) -> Result<()> {
        let account = &mut ctx.accounts.my_account;
        account.authority = ctx.accounts.authority.key();
        account.name = name;
        account.bump = ctx.bumps.my_account;
        emit!(AccountCreated {
            authority: account.authority,
            name: account.name.clone(),
        });
        Ok(())
    }

    pub fn update(ctx: Context<Update>, new_name: String) -> Result<()> {
        require!(new_name.len() <= 32, MyError::NameTooLong);
        ctx.accounts.my_account.name = new_name;
        Ok(())
    }
}
```

## Account Structs & Constraints

```rust
#[derive(Accounts)]
#[instruction(name: String)]
pub struct Initialize<'info> {
    #[account(
        init,
        payer = authority,
        space = 8 + MyAccount::INIT_SPACE,
        seeds = [b"my-account", authority.key().as_ref()],
        bump,
    )]
    pub my_account: Account<'info, MyAccount>,

    #[account(mut)]
    pub authority: Signer<'info>,

    pub system_program: Program<'info, System>,
}

#[derive(Accounts)]
pub struct Update<'info> {
    #[account(
        mut,
        seeds = [b"my-account", authority.key().as_ref()],
        bump = my_account.bump,
        has_one = authority,
    )]
    pub my_account: Account<'info, MyAccount>,

    pub authority: Signer<'info>,
}
```

### All Constraint Types

```rust
#[account(
    init,                                    // Create account
    init_if_needed,                          // Create only if doesn't exist
    payer = authority,                       // Who pays rent
    space = 8 + 32 + 4 + 32,               // Discriminator + fields
    seeds = [b"seed", key.as_ref()],        // PDA seeds
    bump,                                    // Auto-find bump (init) or verify
    has_one = authority,                     // account.authority == authority.key()
    constraint = amount > 0 @ MyError::InvalidAmount,  // Custom constraint
    mut,                                     // Account is mutable
    close = authority,                       // Close account, send lamports to authority
    realloc = 8 + new_size,                 // Resize account data
    realloc::payer = authority,             // Who pays for realloc
    realloc::zero = false,                  // Zero new memory?
)]
```

### Token Account Constraints

```rust
#[account(
    init,
    payer = authority,
    token::mint = mint,
    token::authority = vault_authority,
)]
pub vault: Account<'info, TokenAccount>,

#[account(
    init,
    payer = authority,
    associated_token::mint = mint,
    associated_token::authority = authority,
)]
pub user_ata: Account<'info, TokenAccount>,
```

## Account Data

```rust
#[account]
#[derive(InitSpace)]
pub struct MyAccount {
    pub authority: Pubkey,   // 32 bytes
    #[max_len(32)]
    pub name: String,        // 4 + 32 bytes
    pub bump: u8,            // 1 byte
    pub value: u64,          // 8 bytes
}
// Space = 8 (discriminator) + 32 + 4 + 32 + 1 + 8 = 85
```

**Space calculation rules:**
- `Pubkey`: 32
- `u8/i8/bool`: 1, `u16/i16`: 2, `u32/i32`: 4, `u64/i64`: 8, `u128/i128`: 16
- `String`: 4 (length prefix) + max_chars
- `Vec<T>`: 4 (length prefix) + (T_size × max_items)
- `Option<T>`: 1 + T_size
- Always add 8 for the discriminator

## PDA Patterns

### Derive and use PDAs

```rust
// Seeds with multiple components
#[account(
    init,
    payer = user,
    space = 8 + Vault::INIT_SPACE,
    seeds = [b"vault", user.key().as_ref(), mint.key().as_ref()],
    bump,
)]
pub vault: Account<'info, Vault>,

// Derive on client
const [vaultPda] = PublicKey.findProgramAddressSync(
    [Buffer.from("vault"), user.toBuffer(), mint.toBuffer()],
    programId
);
```

### PDA as signer (for CPIs)

```rust
let seeds = &[b"vault", user.key.as_ref(), &[vault.bump]];
let signer_seeds = &[&seeds[..]];

// Use in CPI
transfer(
    CpiContext::new_with_signer(
        ctx.accounts.token_program.to_account_info(),
        Transfer {
            from: ctx.accounts.vault_token.to_account_info(),
            to: ctx.accounts.user_token.to_account_info(),
            authority: ctx.accounts.vault.to_account_info(),
        },
        signer_seeds,
    ),
    amount,
)?;
```

## CPI Patterns

### Transfer SOL

```rust
let cpi_context = CpiContext::new(
    ctx.accounts.system_program.to_account_info(),
    anchor_lang::system_program::Transfer {
        from: ctx.accounts.from.to_account_info(),
        to: ctx.accounts.to.to_account_info(),
    },
);
anchor_lang::system_program::transfer(cpi_context, amount)?;
```

### SPL Token Operations

```rust
use anchor_spl::token::{self, Transfer, MintTo, Burn, Token, TokenAccount, Mint};

// Transfer tokens
token::transfer(
    CpiContext::new(
        ctx.accounts.token_program.to_account_info(),
        Transfer {
            from: ctx.accounts.from.to_account_info(),
            to: ctx.accounts.to.to_account_info(),
            authority: ctx.accounts.authority.to_account_info(),
        },
    ),
    amount,
)?;

// Mint tokens
token::mint_to(
    CpiContext::new(
        ctx.accounts.token_program.to_account_info(),
        MintTo {
            mint: ctx.accounts.mint.to_account_info(),
            to: ctx.accounts.token_account.to_account_info(),
            authority: ctx.accounts.mint_authority.to_account_info(),
        },
    ),
    amount,
)?;

// Burn tokens
token::burn(
    CpiContext::new(
        ctx.accounts.token_program.to_account_info(),
        Burn {
            mint: ctx.accounts.mint.to_account_info(),
            from: ctx.accounts.token_account.to_account_info(),
            authority: ctx.accounts.authority.to_account_info(),
        },
    ),
    amount,
)?;
```

## Custom Errors

```rust
#[error_code]
pub enum MyError {
    #[msg("Name exceeds 32 characters")]
    NameTooLong,
    #[msg("Insufficient funds for withdrawal")]
    InsufficientFunds,
    #[msg("Unauthorized access")]
    Unauthorized,
    #[msg("Invalid amount: must be greater than zero")]
    InvalidAmount,
}
```

Use with `require!`, `require_keys_eq!`, `require_gt!`, etc:
```rust
require!(amount > 0, MyError::InvalidAmount);
require_keys_eq!(account.authority, signer.key(), MyError::Unauthorized);
require_gt!(balance, amount, MyError::InsufficientFunds);
```

## Events

```rust
#[event]
pub struct AccountCreated {
    pub authority: Pubkey,
    pub name: String,
}

#[event]
pub struct TokensDeposited {
    pub user: Pubkey,
    pub amount: u64,
    pub timestamp: i64,
}

// Emit in instruction handler
emit!(TokensDeposited {
    user: ctx.accounts.user.key(),
    amount,
    timestamp: Clock::get()?.unix_timestamp,
});
```

## Escrow Pattern

```rust
#[account]
#[derive(InitSpace)]
pub struct Escrow {
    pub maker: Pubkey,
    pub mint_a: Pubkey,
    pub mint_b: Pubkey,
    pub amount_a: u64,
    pub amount_b: u64,  // expected amount
    pub bump: u8,
}

pub fn make(ctx: Context<Make>, amount_a: u64, amount_b: u64) -> Result<()> {
    ctx.accounts.escrow.set_inner(Escrow {
        maker: ctx.accounts.maker.key(),
        mint_a: ctx.accounts.mint_a.key(),
        mint_b: ctx.accounts.mint_b.key(),
        amount_a,
        amount_b,
        bump: ctx.bumps.escrow,
    });
    // Transfer tokens A to escrow vault
    token::transfer(
        CpiContext::new(
            ctx.accounts.token_program.to_account_info(),
            Transfer {
                from: ctx.accounts.maker_ata_a.to_account_info(),
                to: ctx.accounts.vault.to_account_info(),
                authority: ctx.accounts.maker.to_account_info(),
            },
        ),
        amount_a,
    )?;
    Ok(())
}
```

## Testing with Anchor

```typescript
import * as anchor from "@coral-xyz/anchor";
import { Program } from "@coral-xyz/anchor";
import { MyProgram } from "../target/types/my_program";
import { expect } from "chai";

describe("my-program", () => {
  const provider = anchor.AnchorProvider.env();
  anchor.setProvider(provider);
  const program = anchor.workspace.MyProgram as Program<MyProgram>;

  it("initializes", async () => {
    const [myAccountPda] = PublicKey.findProgramAddressSync(
      [Buffer.from("my-account"), provider.wallet.publicKey.toBuffer()],
      program.programId
    );

    await program.methods
      .initialize("test")
      .accounts({
        myAccount: myAccountPda,
        authority: provider.wallet.publicKey,
        systemProgram: anchor.web3.SystemProgram.programId,
      })
      .rpc();

    const account = await program.account.myAccount.fetch(myAccountPda);
    expect(account.name).to.equal("test");
    expect(account.authority.toBase58()).to.equal(
      provider.wallet.publicKey.toBase58()
    );
  });
});
```

### Testing with Bankrun (faster)

```typescript
import { startAnchor } from "solana-bankrun";
import { BankrunProvider } from "anchor-bankrun";

const context = await startAnchor(".", [], []);
const provider = new BankrunProvider(context);
const program = new Program(IDL, programId, provider);
```

## Zero-Copy Accounts

For accounts >10KB, use zero-copy to avoid stack/heap issues:

```rust
#[account(zero_copy)]
#[repr(C)]
pub struct BigAccount {
    pub data: [u64; 1000],
}

// In account struct
#[account(
    init,
    payer = user,
    space = 8 + std::mem::size_of::<BigAccount>(),
)]
pub big_account: AccountLoader<'info, BigAccount>,

// Reading
let account = ctx.accounts.big_account.load()?;
// Writing
let mut account = ctx.accounts.big_account.load_mut()?;
```

## Program Upgrades

```bash
# Deploy upgrade
anchor upgrade target/deploy/my_program.so --program-id <PROGRAM_ID>

# Transfer upgrade authority
solana program set-upgrade-authority <PROGRAM_ID> --new-upgrade-authority <NEW_AUTH>

# Make immutable (irreversible!)
solana program set-upgrade-authority <PROGRAM_ID> --final
```

## Cargo.toml Dependencies

```toml
[dependencies]
anchor-lang = { version = "0.30.1", features = ["init-if-needed"] }
anchor-spl = "0.30.1"

[dev-dependencies]
anchor-client = "0.30.1"
```

## Common Mistakes

1. **Forgetting discriminator in space**: Always add 8 bytes for the Anchor discriminator
2. **Wrong seed order**: Seeds must match exactly between `init` and subsequent lookups
3. **Missing `mut`**: Account must be `mut` if you modify it
4. **PDA bump not stored**: Store the bump in the account so you don't recompute it
5. **`has_one` field name mismatch**: The field name in the account struct must match the account name in the Accounts struct
6. **Not closing accounts**: Use `close = recipient` to reclaim rent
7. **Realloc without payer**: `realloc` needs `realloc::payer` when growing
8. **init_if_needed without feature flag**: Requires `features = ["init-if-needed"]` in Cargo.toml
