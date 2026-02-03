# Fluxus AMM

**Fluxus** is a decentralized Automated Market Maker (AMM) built on the Stacks blockchain, enabling trustless token swaps with Bitcoin-level security.

## Overview

Fluxus implements a constant product market maker (x × y = k) protocol, allowing users to:
- Create liquidity pools for token pairs
- Provide liquidity and earn trading fees
- Swap tokens without intermediaries
- Trade with predictable pricing based on pool reserves

## Features

- **Constant Product Formula**: Uses the proven x × y = k algorithm for price discovery
- **0.3% Trading Fee**: Competitive fee structure that rewards liquidity providers
- **Slippage Protection**: Built-in minimum output guarantees for all swaps
- **Multi-Pool Support**: Create and manage multiple trading pairs
- **Bitcoin Security**: Inherits Bitcoin's security through Stacks' unique Proof of Transfer consensus

## Smart Contract Functions

### Pool Management

#### `create-pool`
Creates a new liquidity pool for a token pair.

```clarity
(create-pool (token-x principal) (token-y principal) (amount-x uint) (amount-y uint))
```

**Parameters:**
- `token-x`: First token contract address
- `token-y`: Second token contract address
- `amount-x`: Initial amount of token X
- `amount-y`: Initial amount of token Y

**Returns:** Pool ID

#### `add-liquidity`
Add liquidity to an existing pool and receive LP tokens.

```clarity
(add-liquidity (pool-id uint) (amount-x uint) (amount-y uint) (min-liquidity uint))
```

**Parameters:**
- `pool-id`: The pool identifier
- `amount-x`: Amount of token X to add
- `amount-y`: Amount of token Y to add
- `min-liquidity`: Minimum LP tokens to receive (slippage protection)

**Returns:** Amount of LP tokens minted

#### `remove-liquidity`
Remove liquidity from a pool by burning LP tokens.

```clarity
(remove-liquidity (pool-id uint) (liquidity-amount uint) (min-x uint) (min-y uint))
```

**Parameters:**
- `pool-id`: The pool identifier
- `liquidity-amount`: Amount of LP tokens to burn
- `min-x`: Minimum token X to receive
- `min-y`: Minimum token Y to receive

**Returns:** Tuple with amounts of both tokens received

### Trading

#### `swap-exact-x-for-y`
Swap an exact amount of token X for token Y.

```clarity
(swap-exact-x-for-y (pool-id uint) (amount-in uint) (min-amount-out uint))
```

**Parameters:**
- `pool-id`: The pool identifier
- `amount-in`: Exact amount of token X to swap
- `min-amount-out`: Minimum token Y to receive (slippage protection)

**Returns:** Amount of token Y received

#### `swap-exact-y-for-x`
Swap an exact amount of token Y for token X.

```clarity
(swap-exact-y-for-x (pool-id uint) (amount-in uint) (min-amount-out uint))
```

**Parameters:**
- `pool-id`: The pool identifier
- `amount-in`: Exact amount of token Y to swap
- `min-amount-out`: Minimum token X to receive (slippage protection)

**Returns:** Amount of token X received

### Read-Only Functions

#### `get-pool`
Retrieve pool information.

```clarity
(get-pool (pool-id uint))
```

#### `get-liquidity-balance`
Check a provider's LP token balance.

```clarity
(get-liquidity-balance (pool-id uint) (provider principal))
```

#### `quote-swap`
Get an estimated output amount for a potential swap.

```clarity
(quote-swap (pool-id uint) (token-in principal) (amount-in uint))
```

#### `get-pool-id`
Find the pool ID for a token pair.

```clarity
(get-pool-id (token-x principal) (token-y principal))
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Action restricted to contract owner |
| u101 | `err-not-authorized` | Caller not authorized |
| u102 | `err-insufficient-liquidity` | Not enough liquidity in pool |
| u103 | `err-invalid-amount` | Invalid amount provided |
| u104 | `err-slippage-exceeded` | Slippage tolerance exceeded |
| u105 | `err-zero-amount` | Amount cannot be zero |
| u106 | `err-pool-exists` | Pool already exists |
| u107 | `err-pool-not-found` | Pool does not exist |
| u108 | `err-insufficient-balance` | Insufficient balance |

## How It Works

### Pricing Mechanism

Fluxus uses the constant product formula:

```
x × y = k
```

Where:
- `x` = reserve of token X
- `y` = reserve of token Y
- `k` = constant product

When a swap occurs, the product `k` remains constant (minus fees), ensuring that as one reserve decreases, the other increases proportionally, creating automatic price discovery.

### Fee Structure

- **Trading Fee**: 0.3% of each swap
- **Fee Distribution**: All fees go to liquidity providers proportional to their share of the pool

### Liquidity Provider (LP) Tokens

When you provide liquidity, you receive LP tokens representing your share of the pool. These tokens:
- Can be redeemed for your share of the pool reserves
- Accrue value as trading fees accumulate
- Are calculated using the geometric mean: `sqrt(x × y)`

## Example Usage

### Creating a Pool

```clarity
;; Create a STX/USDA pool with 1000 STX and 50000 USDA
(contract-call? .fluxus-amm create-pool 
  .stx-token 
  .usda-token 
  u1000000000 ;; 1000 STX (in microSTX)
  u50000000000 ;; 50000 USDA
)
```

### Swapping Tokens

```clarity
;; Swap 10 STX for USDA with 1% max slippage
(contract-call? .fluxus-amm swap-exact-x-for-y 
  u0 ;; pool-id
  u10000000 ;; 10 STX
  u495000000 ;; minimum ~495 USDA (1% slippage)
)
```

## Development

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/docs/stacks-cli) - Command-line interface for Stacks

### Testing

```bash
# Run unit tests
clarinet test

# Check contract syntax
clarinet check
```

### Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Security Considerations

- **Slippage Protection**: Always set appropriate minimum output amounts
- **Front-Running**: Consider using private mempools or time-locks for large trades
- **Impermanent Loss**: LPs may experience loss if token prices diverge significantly
- **Smart Contract Risk**: Code is provided as-is; conduct thorough audits before mainnet deployment

## Roadmap

- [ ] Multi-hop routing for indirect token pairs
- [ ] Concentrated liquidity positions
- [ ] Time-weighted average price (TWAP) oracles
- [ ] Governance token and DAO
- [ ] Flash swaps
- [ ] Limit orders

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.