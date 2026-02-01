# DeFi Primitives on Solana

Patterns for AMMs, lending, vaults, oracles, and more.

## Constant Product AMM (x * y = k)

The foundational DEX primitive. Two token reserves, price determined by ratio.

### Core Math

```rust
// Swap: given input amount, calculate output
// x * y = k (invariant)
// (x + dx) * (y - dy) = k
// dy = y * dx / (x + dx)
pub fn calculate_swap_output(
    input_amount: u64,
    input_reserve: u64,
    output_reserve: u64,
    fee_bps: u64,  // e.g., 30 = 0.3%
) -> u64 {
    let input_after_fee = input_amount * (10000 - fee_bps) / 10000;
    let numerator = output_reserve as u128 * input_after_fee as u128;
    let denominator = input_reserve as u128 + input_after_fee as u128;
    (numerator / denominator) as u64
}

// Add liquidity: must maintain ratio
pub fn calculate_liquidity_tokens(
    amount_a: u64,
    reserve_a: u64,
    reserve_b: u64,
    lp_supply: u64,
) -> (u64, u64) {
    let amount_b = (amount_a as u128 * reserve_b as u128 / reserve_a as u128) as u64;
    let lp_tokens = (amount_a as u128 * lp_supply as u128 / reserve_a as u128) as u64;
    (amount_b, lp_tokens)
}
```

### AMM Account Structure (Anchor)

```rust
#[account]
#[derive(InitSpace)]
pub struct Pool {
    pub authority: Pubkey,
    pub mint_a: Pubkey,
    pub mint_b: Pubkey,
    pub vault_a: Pubkey,    // token account holding reserve A
    pub vault_b: Pubkey,    // token account holding reserve B
    pub lp_mint: Pubkey,    // LP token mint
    pub fee_bps: u16,       // fee in basis points
    pub bump: u8,
}
```

## Order Books

### Phoenix (Recommended)

```typescript
import { Phoenix } from '@ellipsis-labs/phoenix-sdk';

const client = await Phoenix.create(connection);
const market = client.markets.get(marketAddress);

// Place limit order
const tx = client.createLimitOrderTransaction({
  marketAddress,
  side: 'Bid',
  price: 1.50,
  size: 100,
  selfTradeBehavior: 'CancelProvide',
});

// Get orderbook
const book = client.getL2OrderBook(marketAddress);
console.log('Best bid:', book.bids[0]);
console.log('Best ask:', book.asks[0]);
```

### OpenBook v2

```typescript
import { OpenBookV2Client } from '@openbook-dex/openbook-v2';

const client = new OpenBookV2Client(provider);
const market = await client.deserializeMarketAccount(marketAddress);
```

## Lending / Borrowing Pattern

### Account Structure

```rust
#[account]
pub struct LendingPool {
    pub mint: Pubkey,
    pub vault: Pubkey,
    pub total_deposits: u64,
    pub total_borrows: u64,
    pub interest_rate_bps: u16,    // annual rate
    pub last_update_slot: u64,
    pub bump: u8,
}

#[account]
pub struct UserPosition {
    pub owner: Pubkey,
    pub pool: Pubkey,
    pub deposited: u64,
    pub borrowed: u64,
    pub last_update_slot: u64,
}
```

### Interest Calculation

```rust
pub fn accrue_interest(pool: &mut LendingPool, current_slot: u64) -> Result<()> {
    let slots_elapsed = current_slot - pool.last_update_slot;
    let slots_per_year: u64 = 63_072_000; // ~2 slots/sec * 31_536_000 sec/year

    let interest = pool.total_borrows as u128
        * pool.interest_rate_bps as u128
        * slots_elapsed as u128
        / (10000 * slots_per_year) as u128;

    pool.total_borrows += interest as u64;
    pool.total_deposits += interest as u64; // interest goes to depositors
    pool.last_update_slot = current_slot;
    Ok(())
}
```

## Vault Pattern (Deposit/Withdraw/Yield)

```rust
#[account]
pub struct Vault {
    pub authority: Pubkey,
    pub mint: Pubkey,
    pub vault_token: Pubkey,  // PDA-owned token account
    pub share_mint: Pubkey,   // receipt token
    pub total_assets: u64,
    pub total_shares: u64,
    pub bump: u8,
}

// Deposit: user sends tokens, receives shares
pub fn deposit(ctx: Context<Deposit>, amount: u64) -> Result<()> {
    let vault = &mut ctx.accounts.vault;
    let shares = if vault.total_shares == 0 {
        amount  // 1:1 for first deposit
    } else {
        amount * vault.total_shares / vault.total_assets
    };

    // Transfer tokens to vault
    token::transfer(/* user → vault_token */)?;

    // Mint shares to user
    token::mint_to(/* share_mint → user_share_ata */)?;

    vault.total_assets += amount;
    vault.total_shares += shares;
    Ok(())
}

// Withdraw: user burns shares, receives tokens
pub fn withdraw(ctx: Context<Withdraw>, shares: u64) -> Result<()> {
    let vault = &mut ctx.accounts.vault;
    let amount = shares * vault.total_assets / vault.total_shares;

    // Burn shares
    token::burn(/* user_share_ata → share_mint */)?;

    // Transfer tokens from vault to user (PDA signer)
    token::transfer(/* vault_token → user, with PDA signer */)?;

    vault.total_assets -= amount;
    vault.total_shares -= shares;
    Ok(())
}
```

## Oracle Integration

### Pyth

```rust
// Anchor
use pyth_solana_receiver_sdk::price_update::{PriceUpdateV2, get_feed_id_from_hex};

#[derive(Accounts)]
pub struct UsePrice<'info> {
    pub price_update: Account<'info, PriceUpdateV2>,
}

pub fn use_price(ctx: Context<UsePrice>) -> Result<()> {
    let price_update = &ctx.accounts.price_update;
    let feed_id = get_feed_id_from_hex(
        "0xff61491a931112ddf1bd8147cd1b641375f79f5825126d665480874634fd0ace" // ETH/USD
    )?;

    let price = price_update.get_price_no_older_than(
        &Clock::get()?,
        60,       // max age in seconds
        &feed_id,
    )?;

    msg!("Price: {} * 10^{}", price.price, price.exponent);
    // ETH at $3000: price=300000000000, exponent=-8 → 3000.00000000
    Ok(())
}
```

```typescript
// Client: get Pyth price account
import { PythSolanaReceiver } from '@pythnetwork/pyth-solana-receiver';

const pythReceiver = new PythSolanaReceiver({ connection, wallet });
const priceFeedAccount = pythReceiver.getPriceFeedAccountAddress(
  0, // shard
  '0xff61491a931112ddf1bd8147cd1b641375f79f5825126d665480874634fd0ace'
);
```

### Switchboard

```rust
use switchboard_on_demand::on_demand::accounts::pull_feed::PullFeedAccountData;

pub fn use_switchboard_price(ctx: Context<UsePrice>) -> Result<()> {
    let feed = PullFeedAccountData::parse(
        ctx.accounts.feed.data.borrow()
    ).map_err(|_| MyError::InvalidOracle)?;

    let price = feed.value()
        .ok_or(MyError::StaleOracle)?;

    msg!("Price: {}", price);
    Ok(())
}
```

## Flash Loans

Pattern: borrow → use → repay in single transaction.

```rust
pub fn flash_borrow(ctx: Context<FlashBorrow>, amount: u64) -> Result<()> {
    // Transfer from pool to borrower
    token::transfer(/* pool → borrower */)?;

    // Record loan (checked in flash_repay)
    ctx.accounts.flash_loan.amount = amount;
    ctx.accounts.flash_loan.fee = amount * 9 / 10000; // 0.09%
    Ok(())
}

pub fn flash_repay(ctx: Context<FlashRepay>) -> Result<()> {
    let loan = &ctx.accounts.flash_loan;
    let repay_amount = loan.amount + loan.fee;

    // Transfer from borrower back to pool
    token::transfer(/* borrower → pool, repay_amount */)?;

    // Close the flash loan account
    // The key: both instructions must be in the same transaction
    Ok(())
}
```

Client builds a single transaction:
```typescript
const tx = new Transaction()
  .add(flashBorrowIx)   // borrow funds
  .add(swapIx)          // use funds (arbitrage, liquidation, etc.)
  .add(flashRepayIx);   // repay with fee
```

## Liquidity Mining

```rust
#[account]
pub struct StakePool {
    pub reward_mint: Pubkey,
    pub stake_mint: Pubkey,
    pub reward_rate: u64,         // rewards per slot per total staked
    pub accumulated_reward_per_share: u128,
    pub last_update_slot: u64,
    pub total_staked: u64,
}

#[account]
pub struct UserStake {
    pub owner: Pubkey,
    pub staked: u64,
    pub reward_debt: u128,  // accumulated_reward_per_share at time of stake
}

pub fn claim_rewards(pool: &StakePool, user: &mut UserStake) -> u64 {
    let pending = (user.staked as u128 * pool.accumulated_reward_per_share / 1e12 as u128)
        - user.reward_debt;
    user.reward_debt = user.staked as u128 * pool.accumulated_reward_per_share / 1e12 as u128;
    pending as u64
}
```

## Common Mistakes

1. **Integer overflow**: Always use `u128` for intermediate math, `checked_*` operations
2. **Stale oracle prices**: Always check `max_age` — never use prices older than 60s
3. **Flash loan reentrancy**: Ensure borrow + repay happen in same tx, validate state
4. **LP token ratio attack**: First depositor can manipulate share price — use minimum initial liquidity
5. **Rounding errors**: Round in protocol's favor (round down for withdrawals, round up for borrows)
6. **Missing slippage checks**: Always let users specify minimum output amount
