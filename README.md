# RentShield Smart Contract

A decentralized rental deposit escrow service built on the Stacks blockchain using Clarity smart contracts.

## Overview

RentShield provides a trustless solution for managing rental security deposits. The contract holds deposits in escrow until the lease ends and property inspection is completed, protecting both tenants and landlords through transparent, blockchain-enforced rules.

## Features

- **Secure Escrow**: Deposits are locked in the smart contract until all conditions are met
- **Time-Based Release**: Leases are tied to specific block heights (lease duration)
- **Inspection Gate**: Landlord must complete inspection before releasing funds
- **Flexible Distribution**: Support for full refunds or partial refunds with damage deductions
- **Tenant Protection**: Emergency release mechanism if landlord delays unreasonably
- **Transparency**: All lease terms and transactions are recorded on-chain

## Contract Functions

### Read-Only Functions

#### `get-lease`
```clarity
(get-lease (lease-id uint))
```
Returns lease details for a given lease ID.

#### `get-tenant-leases`
```clarity
(get-tenant-leases (tenant principal))
```
Returns a list of all lease IDs associated with a tenant (max 20).

#### `get-next-lease-id`
```clarity
(get-next-lease-id)
```
Returns the next available lease ID.

### Public Functions

#### `create-lease`
```clarity
(create-lease (tenant principal) (landlord principal) (deposit-amount uint) (lease-duration-blocks uint))
```
Creates a new lease agreement and locks the deposit.

**Parameters:**
- `tenant`: Principal address of the tenant
- `landlord`: Principal address of the landlord
- `deposit-amount`: Amount of STX to deposit (in microSTX)
- `lease-duration-blocks`: Duration of lease in blocks

**Requirements:**
- Caller must be the tenant
- Tenant must have sufficient STX balance

**Returns:** Lease ID (uint)

#### `complete-inspection`
```clarity
(complete-inspection (lease-id uint))
```
Landlord marks the property inspection as complete.

**Requirements:**
- Caller must be the landlord
- Lease end block must have passed
- Inspection not already completed

#### `release-deposit-to-tenant`
```clarity
(release-deposit-to-tenant (lease-id uint))
```
Releases the full deposit back to the tenant (no damages found).

**Requirements:**
- Caller must be the landlord
- Inspection must be completed
- Funds not already released

#### `release-deposit-with-deduction`
```clarity
(release-deposit-with-deduction (lease-id uint) (tenant-amount uint) (landlord-amount uint))
```
Releases deposit with deductions for damages.

**Parameters:**
- `lease-id`: ID of the lease
- `tenant-amount`: Amount to send to tenant (in microSTX)
- `landlord-amount`: Amount to keep for damages (in microSTX)

**Requirements:**
- Caller must be the landlord
- Inspection must be completed
- `tenant-amount + landlord-amount` must equal original deposit
- Funds not already released

#### `emergency-release`
```clarity
(emergency-release (lease-id uint))
```
Allows tenant to reclaim deposit if landlord doesn't complete inspection within grace period.

**Requirements:**
- Caller must be the tenant
- Lease end block + 144 blocks (~1 day) must have passed
- Funds not already released

## Usage Example

### 1. Create a Lease

```clarity
;; Tenant creates a lease with 100 STX deposit for 4,320 blocks (~30 days)
(contract-call? .rentshield create-lease 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; tenant
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG  ;; landlord
  u100000000  ;; 100 STX (in microSTX)
  u4320       ;; ~30 days
)
```

### 2. Complete Inspection (After Lease Ends)

```clarity
;; Landlord marks inspection complete
(contract-call? .rentshield complete-inspection u1)
```

### 3a. Release Full Deposit (No Damages)

```clarity
;; Landlord releases full deposit to tenant
(contract-call? .rentshield release-deposit-to-tenant u1)
```

### 3b. Release with Deduction (Damages Found)

```clarity
;; Landlord keeps 20 STX for damages, returns 80 STX to tenant
(contract-call? .rentshield release-deposit-with-deduction 
  u1           ;; lease-id
  u80000000    ;; 80 STX to tenant
  u20000000    ;; 20 STX to landlord
)
```

### 4. Emergency Release (If Needed)

```clarity
;; Tenant reclaims deposit after grace period
(contract-call? .rentshield emergency-release u1)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Action requires contract owner |
| u101 | `err-not-found` | Lease not found |
| u102 | `err-unauthorized` | Caller not authorized |
| u103 | `err-already-exists` | Lease already exists |
| u104 | `err-lease-active` | Lease still active or conditions not met |
| u105 | `err-lease-ended` | Lease has ended |
| u106 | `err-insufficient-funds` | Insufficient funds or incorrect amounts |
| u107 | `err-already-completed` | Action already completed |

## Time Calculations

- **Block Time**: ~10 minutes per block on Stacks
- **1 Day**: ~144 blocks
- **1 Week**: ~1,008 blocks
- **1 Month**: ~4,320 blocks
- **1 Year**: ~52,560 blocks

## Security Considerations

1. **Deposit Safety**: Funds are locked in the contract and can only be released according to programmed rules
2. **Time Protection**: Emergency release prevents indefinite fund locking
3. **Authorization**: All actions verify caller identity (tenant vs landlord)
4. **State Validation**: Multiple checks prevent double-spending and invalid state transitions
5. **Audit**: Contract logic is transparent and verifiable on-chain

## Deployment

Deploy using Clarinet or Stacks CLI:

```bash
clarinet contract deploy rentshield
```

## Testing

Test the contract with Clarinet:

```bash
clarinet test
clarinet console
```

## Contributing

Contributions are welcome! Please submit pull requests or open issues for improvements.

## Disclaimer

This smart contract is provided as-is. Users should conduct their own security audits before using in production with real funds.