# HorizonSwap

A decentralized exchange protocol built on the Stacks blockchain, secured by Bitcoin finality. HorizonSwap implements a constant-product automated market maker (AMM) for trustless token swaps.

## Overview

HorizonSwap enables users to:
- Construct liquidity bridges for any token pair
- Supply liquidity and earn trading fees
- Execute token swaps with slippage protection
- Extract liquidity and claim proportional bridge shares

## Features

### Liquidity Bridges
- **Permissionless Creation**: Anyone can construct a new bridge for any token pair
- **Constant Product Formula**: Uses the x*y=k pricing model for predictable swap rates
- **0.3% Trading Fee**: Accrues to liquidity providers

### Liquidity Management
- **Supply Bridge**: Deposit token pairs to earn HORIZON tokens
- **Extract Bridge**: Burn HORIZON tokens to withdraw proportional assets
- **Slippage Protection**: Minimum output parameters prevent unfavorable trades

### Swap Functions
- **Bidirectional Swaps**: Trade asset-north for asset-south or vice versa
- **Project System**: Project swap outputs before execution
- **MEV Protection**: Slippage limits guard against front-running

## Architecture

### State Variables
- `bridge-sequence`: Tracks total number of bridges created

### Data Maps
- `horizon-bridges`: Stores bridge metadata and asset stock
- `horizon-positions`: Tracks HORIZON token positions per trader
- `bridge-registry`: Maps token pairs to bridge IDs

### Key Functions

#### Read-Only
- `get-bridge`: Retrieve bridge data by ID
- `get-horizon-position`: Check HORIZON token position for a trader
- `locate-bridge`: Look up bridge ID by token pair
- `compute-result`: Calculate swap output with fees applied
- `project-swap`: Project swap result before execution

#### Public
- `construct-bridge`: Initialise a new liquidity bridge with seed amounts
- `supply-bridge`: Deposit assets and mint HORIZON tokens
- `extract-bridge`: Burn HORIZON tokens and withdraw assets
- `convert-north-to-south`: Execute asset-north to asset-south swap
- `convert-south-to-north`: Execute asset-south to asset-north swap

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u300 | err-unauthorized | Caller lacks required permissions |
| u301 | err-paused | Contract operations are paused |
| u302 | err-insufficient-liquidity | Bridge lacks sufficient stock |
| u303 | err-invalid-value | Invalid calculation result |
| u304 | err-slippage-exceeded | Output below minimum threshold |
| u305 | err-zero-amount | Zero amount provided |
| u306 | err-bridge-exists | Bridge already exists for token pair |
| u307 | err-bridge-not-found | Bridge does not exist |
| u308 | err-insufficient-balance | Insufficient HORIZON token balance |

## Usage Examples

### Constructing a Bridge
```clarity
(contract-call? .horizonswap construct-bridge
  'SP2..asset-north
  'SP2..asset-south
  u1000000
  u1000000)
```

### Supplying a Bridge
```clarity
(contract-call? .horizonswap supply-bridge
  u0        ;; bridge-id
  u500000   ;; amount-north
  u500000   ;; amount-south
  u1000)    ;; min-horizon
```

### Swapping Tokens
```clarity
(contract-call? .horizonswap convert-north-to-south
  u0        ;; bridge-id
  u10000    ;; amount-in
  u9500)    ;; min-out
```

### Extracting from a Bridge
```clarity
(contract-call? .horizonswap extract-bridge
  u0       ;; bridge-id
  u5000    ;; horizon-burned
  u4900    ;; min-north
  u4900)   ;; min-south
```

## Security Considerations

- Always use minimum output parameters to guard against slippage
- Verify bridge data before executing large trades
- Large swaps may experience significant price impact
- Liquidity providers may be exposed to impermanent loss

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Security**: Bitcoin-anchored
- **Fee**: 0.3% per swap to liquidity providers
- **Pricing Model**: Constant product (x*y=k)
- **LP Token**: HORIZON

## Development

### Prerequisites
- Clarinet CLI
- Stacks wallet
- Node.js (for testing)

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```