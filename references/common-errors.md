# Common Solana Errors & Fixes

Every error a Solana developer hits, with causes and solutions.

## Transaction-Level Errors

### "Transaction simulation failed: Error processing Instruction N"

**What it means:** An instruction in your transaction failed during simulation.

**Common causes:**
- Any of the specific errors below
- Wrong accounts passed to the instruction
- Missing signer

**Fix:** Read the full error message — it includes the specific program error. Check logs with:
```typescript
const sim = await connection.simulateTransaction(tx);
console.log(sim.value.logs);
```

### "Blockhash not found" / "Transaction expired"

**What it means:** The transaction's blockhash is too old (>~60s / ~150 slots).

**Causes:**
- Took too long to sign/submit
- Network congestion
- Using a cached blockhash

**Fix:**
```typescript
// Always get fresh blockhash right before sending
const { blockhash, lastValidBlockHeight } = await connection.getLatestBlockhash();
tx.recentBlockhash = blockhash;

// Use confirmation with block height
await connection.confirmTransaction({
  signature: sig,
  blockhash,
  lastValidBlockHeight,
});
```

### "Transaction too large"

**What it means:** Serialized transaction exceeds 1232 bytes.

**Causes:**
- Too many instructions
- Too many accounts
- Large instruction data

**Fix:**
- Use Address Lookup Tables (ALTs) to compress account keys
- Split into multiple transactions
- Reduce instruction data size

```typescript
// Use versioned transactions with ALTs
const messageV0 = new TransactionMessage({
  payerKey: payer.publicKey,
  recentBlockhash: blockhash,
  instructions,
}).compileToV0Message([lookupTableAccount]);
```

### "Attempt to debit an account but found no record of a prior credit"

**What it means:** The account has never received SOL (doesn't exist on-chain).

**Fix:** Airdrop or transfer SOL to the account first:
```bash
solana airdrop 1 <ADDRESS>    # devnet only
solana transfer <ADDRESS> 0.1  # from funded wallet
```

## Account Errors

### AccountNotInitialized

**What it means:** The account exists but hasn't been initialized by the expected program.

**Causes:**
- Forgot to call initialize instruction
- Wrong account passed
- Account owned by System Program (not your program)

**Fix:** Initialize the account first, or use `init` constraint in Anchor.

### "Account already in use"

**What it means:** Trying to `init` an account that already exists.

**Fix:**
```rust
// Use init_if_needed (requires feature flag)
#[account(
    init_if_needed,
    payer = user,
    space = 8 + MyAccount::INIT_SPACE,
    seeds = [b"my-account", user.key().as_ref()],
    bump,
)]
pub my_account: Account<'info, MyAccount>,
```

Or check if account exists before creating:
```typescript
const accountInfo = await connection.getAccountInfo(pda);
if (!accountInfo) {
  // Initialize
}
```

### InsufficientFundsForRent

**What it means:** The account doesn't have enough lamports to be rent-exempt.

**Fix:** Calculate required lamports:
```rust
let rent = Rent::get()?;
let min_balance = rent.minimum_balance(data_len);
```

```typescript
const lamports = await connection.getMinimumBalanceForRentExemption(dataSize);
```

### "IncorrectProgramId" / "Account is not owned by the expected program"

**What it means:** The account's `owner` field doesn't match what your program expects.

**Causes:**
- Passing a System Program account where a program account is expected
- Passing an account owned by a different program

**Fix:** Verify account ownership:
```rust
if account.owner != &expected_program_id {
    return Err(ProgramError::IncorrectProgramId);
}
```

## Compute Errors

### "Program failed to complete" / "Computational budget exceeded"

**What it means:** Instruction used more than its allocated compute units.

**Default:** 200,000 CU per instruction, 1,400,000 CU per transaction.

**Fix:**
```typescript
// Request more compute units
tx.add(
  ComputeBudgetProgram.setComputeUnitLimit({ units: 400_000 })
);
```

**Optimization tips:**
- Avoid unnecessary logging (`msg!` costs CU)
- Use zero-copy for large accounts
- Minimize CPI depth
- Pre-compute values off-chain

### "Program log: panicked at 'attempt to subtract with overflow'"

**What it means:** Unsigned integer underflow (e.g., `0u64 - 1`).

**Fix:** Use checked math:
```rust
let result = a.checked_sub(b).ok_or(MyError::Underflow)?;
```

## Anchor-Specific Errors

### Error Code Reference

| Code (hex) | Code (dec) | Name | Common Cause |
|------------|-----------|------|-------------|
| 0x0 | 0 | First custom error | Check your `#[error_code]` enum |
| 0x1 | 1 | Second custom error | Check your `#[error_code]` enum |
| 0x7d1 | 2001 | ConstraintMut | Account missing `mut` constraint |
| 0x7d2 | 2002 | ConstraintHasOne | `has_one` field doesn't match |
| 0x7d3 | 2003 | ConstraintSigner | Expected signer, but account isn't |
| 0x7d6 | 2006 | ConstraintSeeds | PDA seeds don't produce expected address |
| 0x7d8 | 2008 | ConstraintSpace | Not enough space for account |
| 0xbbf | 3007 | AccountNotInitialized | Account data is empty |
| 0xbc0 | 3008 | AccountOwnedByWrongProgram | Wrong owner |
| 0xbc4 | 3012 | AccountNotMutable | Missing `mut` in account struct |
| 0x1770 | 6000+ | Custom errors | Your `#[error_code]` errors start at 6000 |

### ConstraintSeeds (0x7d6)

**What it means:** The PDA derived from seeds doesn't match the passed account.

**Causes:**
- Seeds in different order than declared
- Missing or extra seed component
- Using wrong key (e.g., `mint` instead of `user`)
- String encoding mismatch

**Fix:**
```rust
// Rust seeds
seeds = [b"vault", user.key().as_ref(), mint.key().as_ref()]

// Must match exactly on client
const [pda] = PublicKey.findProgramAddressSync(
  [Buffer.from("vault"), user.toBuffer(), mint.toBuffer()],
  programId
);
```

### ConstraintHasOne (0x7d2)

**What it means:** The `has_one = X` constraint failed.

**How it works:** `has_one = authority` checks that `my_account.authority == authority.key()`.

**Common cause:** The field name in your account struct must match the account name in the Accounts struct:

```rust
#[account]
pub struct MyAccount {
    pub authority: Pubkey,  // ← this field name
}

#[derive(Accounts)]
pub struct Update<'info> {
    #[account(has_one = authority)]
    pub my_account: Account<'info, MyAccount>,
    pub authority: Signer<'info>,  // ← must match field name
}
```

### AccountNotMutable (0xbc4)

**What it means:** You're modifying an account that isn't marked as mutable.

**Fix:** Add `mut`:
```rust
#[account(mut)]
pub my_account: Account<'info, MyAccount>,

#[account(mut)]
pub payer: Signer<'info>,
```

### "AnchorError: 8 byte discriminator did not match"

**What it means:** The account data doesn't match the expected account type.

**Causes:**
- Wrong account passed
- Account initialized by different program
- Account type changed between deploys

**Fix:** Verify you're passing the correct account. If migrating, add a migration instruction.

## SPL Token Errors

### "TokenAccountNotFoundError"

**Fix:** Create the associated token account first:
```typescript
const ata = await getOrCreateAssociatedTokenAccount(
  connection, payer, mint, owner
);
```

### "owner does not match" (Token transfer)

**What it means:** The signer isn't the owner of the source token account.

**Fix:** The `authority` in the transfer must be the token account owner (or an approved delegate).

### "insufficient funds"

**What it means:** Token account doesn't have enough tokens.

**Fix:** Check balance before transfer:
```typescript
const account = await getAccount(connection, tokenAccountAddress);
console.log('Balance:', account.amount);
```

## Debugging Tips

```typescript
// 1. Simulate first
const sim = await connection.simulateTransaction(tx);
console.log(sim.value.logs);
console.log(sim.value.err);

// 2. Check account state
const info = await connection.getAccountInfo(address);
console.log('Owner:', info?.owner.toBase58());
console.log('Data length:', info?.data.length);
console.log('Lamports:', info?.lamports);

// 3. Decode Anchor errors
// Custom error 0x1772 = 6002 decimal = 3rd error in your enum (6000+2)

// 4. Check transaction on explorer
console.log(`https://explorer.solana.com/tx/${signature}?cluster=devnet`);
```

## Common Mistakes

1. **Not reading the full error**: The error message usually tells you exactly what's wrong
2. **Confusing hex and decimal error codes**: Anchor shows hex, explorer shows decimal
3. **Not simulating first**: Always simulate before sending to see logs
4. **Wrong cluster**: Make sure client and program are on the same network
5. **Stale account data**: Fetch account data fresh before building transactions
