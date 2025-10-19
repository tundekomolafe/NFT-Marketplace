# NFT Marketplace Smart Contract

A decentralized NFT marketplace built on Stacks blockchain using Clarity smart contract language. Features include escrow-protected trades, creator royalties, offer system, and comprehensive marketplace analytics.

## Features

### Core NFT Functionality
- **Mint NFTs**: Create unique NFTs with customizable royalty percentages (0-10%)
- **Transfer NFTs**: Direct peer-to-peer NFT transfers
- **Ownership Tracking**: Immutable on-chain ownership records

### Marketplace Operations
- **List/Unlist**: Sellers can list NFTs at any price and unlist anytime
- **Buy NFTs**: Instant purchase with automatic fee distribution
- **Update Pricing**: Sellers can adjust listing prices without unlisting
- **Platform Fees**: Configurable marketplace fee (default: 2.5%)

### Offer System
- **Make Offers**: Buyers can make offers with escrowed STX tokens
- **Time-Limited**: Offers expire after specified block duration
- **Accept/Cancel**: Sellers accept offers or buyers cancel to retrieve funds

### Creator Royalties
- **Automatic Distribution**: Royalties paid to original creators on every secondary sale
- **Configurable Rate**: Set at mint time, enforced permanently (max 10%)
- **Seamless Integration**: Built into all sale transactions

### Security Features
- **Emergency Pause**: Contract owner can pause all trading operations
- **Authorization Checks**: Only owners can list, transfer, or modify their NFTs
- **Self-Transfer Protection**: Prevents accidental self-transactions
- **Input Validation**: Price and royalty percentage limits enforced

## Contract Functions

### Public Functions

#### NFT Management
```clarity
(mint-nft (token-id uint) (royalty-pct uint))
```
Mint a new NFT with specified royalty percentage. Returns token ID on success.

```clarity
(transfer-nft (token-id uint) (recipient principal))
```
Transfer NFT ownership to another address. NFT must not be listed.

#### Marketplace Operations
```clarity
(list-nft (token-id uint) (price uint))
```
List an NFT for sale at specified price in microSTX.

```clarity
(unlist-nft (token-id uint))
```
Remove NFT from marketplace listings.

```clarity
(update-price (token-id uint) (new-price uint))
```
Change the listing price without unlisting.

```clarity
(buy-nft (token-id uint))
```
Purchase a listed NFT. Automatically handles fees and royalties.

#### Offer System
```clarity
(make-offer (token-id uint) (amount uint) (duration uint))
```
Submit an offer with escrowed funds. Duration in blocks.

```clarity
(accept-offer (token-id uint) (buyer principal))
```
Accept a pending offer. NFT ownership transfers immediately.

```clarity
(cancel-offer (token-id uint))
```
Cancel your offer and retrieve escrowed funds.

#### Admin Functions
```clarity
(set-platform-fee (new-fee uint))
```
Update platform fee percentage (owner only, max 10%).

```clarity
(toggle-pause)
```
Pause/unpause marketplace operations (owner only).

### Read-Only Functions

```clarity
(get-listing (token-id uint))
```
Returns listing details: seller, price, and listed-at block height.

```clarity
(get-owner (token-id uint))
```
Returns current NFT owner address.

```clarity
(get-offer (token-id uint) (buyer principal))
```
Returns offer details: amount and expiration block.

```clarity
(get-platform-fee)
```
Returns current platform fee in basis points (250 = 2.5%).

```clarity
(get-user-stats (user principal))
```
Returns user's total sales and purchases count.

```clarity
(get-marketplace-stats)
```
Returns total sales, volume, platform fee, and pause status.

```clarity
(get-royalty-info (token-id uint))
```
Returns creator address and royalty percentage for an NFT.

```clarity
(is-paused)
```
Returns current contract pause status.

## Fee Structure

### Platform Fee
- Default: **2.5%** (250 basis points)
- Maximum: **10%** (1000 basis points)
- Configurable by contract owner
- Collected on all sales

### Royalty Fee
- Range: **0-10%** of sale price
- Set at mint time by creator
- Paid on all secondary sales
- Immutable after minting

### Fee Distribution Flow
1. Buyer pays full listing price
2. Royalty fee → Original creator (if applicable)
3. Platform fee → Contract owner
4. Remaining amount → Seller

## Error Codes

| Code | Name | Description |
|------|------|-------------|
| u100 | err-owner-only | Caller is not contract owner |
| u101 | err-not-found | NFT or listing not found |
| u102 | err-already-listed | NFT is already listed |
| u103 | err-not-listed | NFT is not currently listed |
| u104 | err-insufficient-funds | Insufficient STX balance |
| u105 | err-unauthorized | Caller not authorized for action |
| u106 | err-invalid-price | Price is zero or exceeds maximum |
| u107 | err-self-transfer | Cannot transfer to self |
| u108 | err-paused | Contract is paused |

## Usage Examples

### Minting an NFT
```clarity
;; Mint NFT #1 with 5% royalty
(contract-call? .nft-marketplace mint-nft u1 u500)
```

### Listing for Sale
```clarity
;; List NFT #1 for 1000 STX (1,000,000,000 microSTX)
(contract-call? .nft-marketplace list-nft u1 u1000000000)
```

### Making an Offer
```clarity
;; Offer 800 STX for NFT #1, expires in 144 blocks (~24 hours)
(contract-call? .nft-marketplace make-offer u1 u800000000 u144)
```

### Buying an NFT
```clarity
;; Purchase listed NFT #1
(contract-call? .nft-marketplace buy-nft u1)
```

## Security Considerations

1. **Escrow Safety**: Offer funds are held by contract, not seller
2. **Reentrancy Protection**: Uses Clarity's built-in safety features
3. **Owner Validation**: All sensitive operations verify caller identity
4. **Pause Mechanism**: Emergency stop for critical vulnerabilities
5. **Immutable Royalties**: Cannot be changed after minting

## Gas Optimization

- Efficient map lookups with composite keys
- Minimal storage operations
- Batched fee calculations
- Direct STX transfers without intermediary storage

## Development

### Prerequisites
- Clarity CLI or Clarinet
- Stacks blockchain node (testnet/mainnet)
- STX tokens for gas fees

### Deployment
```bash
clarinet deploy --testnet
```

### Testing
```bash
clarinet test
```
