#!/bin/bash
set -e

PROJECT_NAME="${1:?Usage: ./scaffold-native.sh <project-name>}"
CRATE_NAME="${PROJECT_NAME//-/_}"

echo "🔧 Scaffolding native Solana program: $PROJECT_NAME"

mkdir -p "$PROJECT_NAME/src"
cd "$PROJECT_NAME"

# Create Cargo.toml
cat > Cargo.toml << EOF
[package]
name = "$CRATE_NAME"
version = "0.1.0"
edition = "2021"

[lib]
crate-type = ["cdylib", "lib"]

[dependencies]
solana-program = "1.18"
borsh = "0.10"
borsh-derive = "0.10"
thiserror = "1.0"
num-derive = "0.4"
num-traits = "0.2"

[profile.release]
overflow-checks = true
lto = "fat"
codegen-units = 1
opt-level = 3
EOF

# Create lib.rs
cat > src/lib.rs << 'LIBEOF'
use borsh::{BorshDeserialize, BorshSerialize};
use solana_program::{
    account_info::{next_account_info, AccountInfo},
    entrypoint,
    entrypoint::ProgramResult,
    msg,
    program::invoke_signed,
    program_error::ProgramError,
    pubkey::Pubkey,
    rent::Rent,
    system_instruction,
    sysvar::Sysvar,
};

entrypoint!(process_instruction);

#[derive(BorshSerialize, BorshDeserialize, Debug)]
pub struct CounterAccount {
    pub authority: Pubkey,
    pub count: u64,
    pub bump: u8,
}

impl CounterAccount {
    pub const SIZE: usize = 32 + 8 + 1;
}

pub fn process_instruction(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    instruction_data: &[u8],
) -> ProgramResult {
    let instruction = instruction_data
        .first()
        .ok_or(ProgramError::InvalidInstructionData)?;

    match instruction {
        0 => initialize(program_id, accounts),
        1 => increment(program_id, accounts),
        _ => Err(ProgramError::InvalidInstructionData),
    }
}

fn initialize(program_id: &Pubkey, accounts: &[AccountInfo]) -> ProgramResult {
    let accounts_iter = &mut accounts.iter();
    let counter = next_account_info(accounts_iter)?;
    let authority = next_account_info(accounts_iter)?;
    let system_program = next_account_info(accounts_iter)?;

    if !authority.is_signer {
        return Err(ProgramError::MissingRequiredSignature);
    }

    let (pda, bump) = Pubkey::find_program_address(
        &[b"counter", authority.key.as_ref()],
        program_id,
    );
    if pda != *counter.key {
        return Err(ProgramError::InvalidSeeds);
    }

    let rent = Rent::get()?;
    let space = CounterAccount::SIZE;
    let lamports = rent.minimum_balance(space);

    invoke_signed(
        &system_instruction::create_account(
            authority.key, counter.key, lamports, space as u64, program_id,
        ),
        &[authority.clone(), counter.clone(), system_program.clone()],
        &[&[b"counter", authority.key.as_ref(), &[bump]]],
    )?;

    let data = CounterAccount {
        authority: *authority.key,
        count: 0,
        bump,
    };
    data.serialize(&mut &mut counter.data.borrow_mut()[..])?;

    msg!("Counter initialized for {}", authority.key);
    Ok(())
}

fn increment(program_id: &Pubkey, accounts: &[AccountInfo]) -> ProgramResult {
    let accounts_iter = &mut accounts.iter();
    let counter = next_account_info(accounts_iter)?;
    let authority = next_account_info(accounts_iter)?;

    if counter.owner != program_id {
        return Err(ProgramError::IncorrectProgramId);
    }
    if !authority.is_signer {
        return Err(ProgramError::MissingRequiredSignature);
    }

    let mut data = CounterAccount::try_from_slice(&counter.data.borrow())?;
    if data.authority != *authority.key {
        return Err(ProgramError::InvalidAccountData);
    }

    data.count = data.count.checked_add(1).ok_or(ProgramError::ArithmeticOverflow)?;
    data.serialize(&mut &mut counter.data.borrow_mut()[..])?;

    msg!("Counter incremented to {}", data.count);
    Ok(())
}
LIBEOF

# Create .gitignore
cat > .gitignore << 'GIEOF'
target/
test-ledger/
GIEOF

echo ""
echo "✅ Native program scaffolded: $PROJECT_NAME"
echo ""
echo "Next steps:"
echo "  cd $PROJECT_NAME"
echo "  cargo build-sbf"
echo "  solana program deploy target/deploy/${CRATE_NAME}.so"
