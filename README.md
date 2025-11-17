# Cross-Chain Liquidity Aggregator Smart Contract

## Overview
A production-grade Clarity smart contract implementing a decentralized liquidity aggregator with automated market maker (AMM) mechanics. This contract enables multi-pool liquidity management, token swaps, and fee collection on the Stacks blockchain.

## Key Features
- **Multi-Pool Liquidity Management**: Create and manage unlimited trading pairs with dual-token pools
- **LP Token System**: Automated liquidity provider token allocation and redemption
- **AMM Swap Engine**: Constant product formula (xy=k) for price discovery and token exchanges
- **Slippage Protection**: User-defined minimum output to prevent unfavorable trades
- **Fee Collection**: 0.30% fee on swaps with owner-controlled fee claiming
- **Access Control**: Owner-only functions with comprehensive permission checks
- **Robust Validation**: Full input validation and error handling for all operations

## Contract Specifications
- **Total Lines**: 290 (optimized for gas efficiency)
- **Language**: Clarity
- **Network**: Stacks (Bitcoin L2)
- **Public Functions**: 6 core functions + 4 read-only queries
- **Error Codes**: 8 distinct error types

## Core Functions

### Pool Management
```clar
(create-pool token-a token-b amount-a amount-b)
```

Creates a new liquidity pool with specified token pairs and initial reserves. Returns pool ID on success.

```plaintext
(add-liquidity pool-id amount-a amount-b)
```

Deposits tokens into an existing pool and receives LP tokens proportional to contribution.

```plaintext
(remove-liquidity pool-id lp-amount)
```

Withdraws liquidity by burning LP tokens and receiving underlying reserves.

### Swaps & Fees

```plaintext
(swap-tokens pool-id token-in amount-in min-out)
```

Executes a token swap using AMM mechanics with slippage protection.

```plaintext
(claim-fees token)
```

Allows contract owner to claim accumulated protocol fees (owner-only).

### Read-Only Queries

```plaintext
(get-pool pool-id)          ;; View pool reserves and LP token count
(get-lp-balance user pool-id)    ;; Check user's LP token balance
(get-accumulated-fees token)     ;; View pending fees for a token
(get-next-pool-id)          ;; Get next available pool ID
```

## Usage Examples

### Create a Pool

```plaintext
(contract-call? .liquidity-aggregator create-pool
  'ST1PQHQV0NNYJYSYDG46PAXKXPJXCJSXWF57B01EJ  ;; token-a
  'ST2CY5V39NAYqtg7FQQ5TS6XE4EJJEMAHU51N34SE  ;; token-b
  u1000000                                      ;; amount-a (1M units)
  u2000000)                                     ;; amount-b (2M units)
```

### Add Liquidity

```plaintext
(contract-call? .liquidity-aggregator add-liquidity
  u0              ;; pool-id
  u500000         ;; amount-a
  u1000000)       ;; amount-b
```

### Execute Swap

```plaintext
(contract-call? .liquidity-aggregator swap-tokens
  u0                                              ;; pool-id
  'ST1PQHQV0NNYJYSYDG46PAXKXPJXCJSXWF57B01EJ   ;; token-in
  u100000                                         ;; amount-in
  u95000)                                         ;; min-out (5% slippage tolerance)
```

## Error Codes

| Code | Constant | Description
|-----|-----|-----
| u100 | ERR-OWNER-ONLY | Function requires contract owner
| u101 | ERR-POOL-NOT-FOUND | Pool ID does not exist or inactive
| u102 | ERR-INSUFFICIENT-LIQUIDITY | Not enough reserves for operation
| u103 | ERR-INVALID-AMOUNT | Amount must be greater than zero
| u104 | ERR-SLIPPAGE-EXCEEDED | Output below minimum threshold
| u105 | ERR-INVALID-TOKEN | Invalid or mismatched token principal
| u106 | ERR-INVALID-POOL | Pool ID outside valid range


## Architecture

### Data Structures

1. **pools** (map): Stores pool configuration, reserves, and LP token supply
2. **user-lp-balance** (map): Tracks LP token holdings per user per pool
3. **accumulated-fees** (map): Tracks unclaimed protocol fees by token


### State Variables

- `next-pool-id` (uint): Counter for assigning unique pool IDs
- `CONTRACT-OWNER` (principal): Immutable owner address for admin functions


### Fee Mechanism

- Every swap charges **0.30%** fee on input amount
- Fees accumulated in `accumulated-fees` map
- Owner can claim fees anytime via `claim-fees` function
- Fee tokens remain in contract until explicitly claimed


## Security Considerations

✓ **Input Validation**: All parameters validated before state changes✓ **Access Control**: Owner functions protected with caller verification✓ **Overflow Protection**: Uses Clarity's native uint safety✓ **Reentrancy Safety**: No external calls; state changes atomic✓ **Slippage Protection**: User-defined minimum output prevents sandwich attacks

## Deployment

1. Compile the contract: `clarinet contract build`
2. Deploy to Testnet: `clarinet deploy --testnet`
3. Deploy to Mainnet: `clarinet deploy --mainnet`


## Future Enhancements

- Multi-hop routing for optimal swap paths
- Dynamic fee tiers based on pool TVL
- Governance token integration
- Flash loan support
- Liquidity mining rewards


## Gas Optimization Notes

- LP token calculations use integer division to minimize operations
- Map operations optimized with simple key types
- Fee accumulation avoids frequent contract calls
- Read-only functions execute without state changes

