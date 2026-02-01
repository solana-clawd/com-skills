# Native Rust Program Development

Build Solana programs without frameworks. Maximum control, minimal dependencies.

## When to Use Native vs Anchor

| Native | Anchor |
|--------|--------|
| Need minimal binary size | Want rapid development |
| Learning Solana internals | Most production apps |
| Optimizing compute units | Team collaboration |
| Avoiding framework lock-in | Need auto-generated IDL |

## Program Entry Point

```rust
use solana_program::{
    account_info::{next_account_info, AccountInfo},
    entrypoint,
    entrypoint::ProgramResult,
    msg,
    program_error::ProgramError,
    pubkey::Pubkey,
};

entrypoint!(process_instruction);

pub fn process_instruction(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    instruction_data: &[u8],
) -> ProgramResult {
    let instruction = instruction_data
        .first()
        .ok_or(ProgramError::InvalidInstructionData)?;

    match instruction {
        0 => initialize(program_id, accounts, &instruction_data[1..]),
        1 => update(program_id, accounts, &instruction_data[1..]),
        _ => Err(ProgramError::InvalidInstructionData),
    }
}
```

## Account Deserialization with Borsh

```rust
use borsh::{BorshDeserialize, BorshSerialize};

#[derive(BorshSerialize, BorshDeserialize, Debug)]
pub struct CounterAccount {
    pub authority: Pubkey,
    pub count: u64,
    pub bump: u8,
}

impl CounterAccount {
    pub const SIZE: usize = 32 + 8 + 1; // Pubkey + u64 + u8
}

fn initialize(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    _data: &[u8],
) -> ProgramResult {
    let accounts_iter = &mut accounts.iter();
    let counter = next_account_info(accounts_iter)?;
    let authority = next_account_info(accounts_iter)?;
    let system_program = next_account_info(accounts_iter)?;

    // Verify signer
    if !authority.is_signer {
        return Err(ProgramError::MissingRequiredSignature);
    }

    // Derive PDA
    let (pda, bump) = Pubkey::find_program_address(
        &[b"counter", authority.key.as_ref()],
        program_id,
    );
    if pda != *counter.key {
        return Err(ProgramError::InvalidSeeds);
    }

    // Create account via CPI
    let rent = solana_program::rent::Rent::get()?;
    let space = CounterAccount::SIZE;
    let lamports = rent.minimum_balance(space);

    solana_program::program::invoke_signed(
        &solana_program::system_instruction::create_account(
            authority.key,
            counter.key,
            lamports,
            space as u64,
            program_id,
        ),
        &[authority.clone(), counter.clone(), system_program.clone()],
        &[&[b"counter", authority.key.as_ref(), &[bump]]],
    )?;

    // Serialize data
    let account_data = CounterAccount {
        authority: *authority.key,
        count: 0,
        bump,
    };
    account_data.serialize(&mut &mut counter.data.borrow_mut()[..])?;

    msg!("Counter initialized for {}", authority.key);
    Ok(())
}
```

## Reading and Writing Account Data

```rust
fn increment(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    _data: &[u8],
) -> ProgramResult {
    let accounts_iter = &mut accounts.iter();
    let counter = next_account_info(accounts_iter)?;
    let authority = next_account_info(accounts_iter)?;

    // Verify ownership
    if counter.owner != program_id {
        return Err(ProgramError::IncorrectProgramId);
    }

    // Deserialize
    let mut counter_data = CounterAccount::try_from_slice(&counter.data.borrow())?;

    // Verify authority
    if counter_data.authority != *authority.key {
        return Err(ProgramError::InvalidAccountData);
    }
    if !authority.is_signer {
        return Err(ProgramError::MissingRequiredSignature);
    }

    // Update
    counter_data.count = counter_data.count.checked_add(1)
        .ok_or(ProgramError::ArithmeticOverflow)?;

    // Serialize back
    counter_data.serialize(&mut &mut counter.data.borrow_mut()[..])?;

    Ok(())
}
```

## Invoking Other Programs

### Transfer SOL

```rust
use solana_program::program::invoke;
use solana_program::system_instruction;

invoke(
    &system_instruction::transfer(from.key, to.key, lamports),
    &[from.clone(), to.clone()],
)?;
```

### Transfer SOL from PDA (no System Program needed)

```rust
// Direct lamport manipulation — works for PDA-owned accounts
**from.try_borrow_mut_lamports()? -= amount;
**to.try_borrow_mut_lamports()? += amount;
```

### Invoke with PDA Signer

```rust
use solana_program::program::invoke_signed;

invoke_signed(
    &spl_token::instruction::transfer(
        token_program.key,
        source.key,
        destination.key,
        authority.key,
        &[],
        amount,
    )?,
    &[source.clone(), destination.clone(), authority.clone()],
    &[&[b"vault", user.key.as_ref(), &[bump]]],
)?;
```

## Cargo.toml

```toml
[package]
name = "my-program"
version = "0.1.0"
edition = "2021"

[lib]
crate-type = ["cdylib", "lib"]

[dependencies]
solana-program = "1.18"
borsh = "0.10"
borsh-derive = "0.10"

[profile.release]
overflow-checks = true
lto = "fat"
codegen-units = 1
opt-level = 3
```

## Build & Deploy

```bash
cargo build-sbf
solana program deploy target/deploy/my_program.so
```

## Custom Errors

```rust
use solana_program::program_error::ProgramError;
use num_derive::FromPrimitive;
use thiserror::Error;

#[derive(Error, Debug, Clone, FromPrimitive)]
pub enum MyError {
    #[error("Unauthorized")]
    Unauthorized = 0,
    #[error("Overflow")]
    Overflow = 1,
}

impl From<MyError> for ProgramError {
    fn from(e: MyError) -> Self {
        ProgramError::Custom(e as u32)
    }
}
```

## Common Mistakes

1. **Not checking account ownership**: Always verify `account.owner == program_id` for data accounts
2. **Not checking signers**: Always verify `account.is_signer` for authority accounts
3. **Forgetting `invoke_signed`**: PDAs need signed invocations, not regular `invoke`
4. **Arithmetic overflow**: Use `checked_add`, `checked_sub`, `checked_mul`
5. **Wrong account order**: `next_account_info` consumes accounts in order — must match client-side
6. **Not verifying PDA**: Always re-derive the PDA and compare to the passed account
7. **Mutable borrow conflicts**: Can't borrow `data` and `lamports` simultaneously — restructure code
