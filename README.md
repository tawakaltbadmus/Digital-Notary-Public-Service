# Digital Notary Public Service Smart Contract

A decentralized document notarization system built on the Stacks blockchain using Clarity smart contracts. This service enables authorized notaries to certify documents with cryptographic proof, timestamps, and witness verification.

## Overview

This smart contract provides a trustless, transparent, and immutable platform for document notarization. It eliminates the need for traditional notary services by leveraging blockchain technology to create verifiable, tamper-proof records of document authenticity.

## Features

### 🔐 Core Functionality
- **Document Notarization**: Hash-based document certification with metadata and witnesses
- **Verification System**: Real-time validation of document authenticity and validity
- **Expiration Management**: Time-bound certifications with extension capabilities
- **Revocation System**: Document owners and notaries can revoke certifications

### 👥 Notary Management
- **Registration System**: Notaries register with license numbers
- **Authorization Control**: Admin can activate/deactivate notaries
- **Reputation Tracking**: Community-driven rating system (0-100 scale)
- **Performance Metrics**: Track total notarizations per notary

### 💰 Economic Model
- **Configurable Fees**: Admin-adjustable notarization costs (default: 1 STX)
- **Extension Pricing**: Half-price for document expiry extensions
- **Fee Collection**: Centralized fee management with withdrawal function

### 🛡️ Security Features
- **Input Validation**: Comprehensive checks on all untrusted data
- **Access Control**: Role-based permissions (owner, notary, admin)
- **Emergency Pause**: Contract can be paused by admin
- **Expiry Limits**: Maximum notarization period (default: ~1 year)

## Contract Architecture

### Data Structures

**Notarized Documents**
```clarity
{
  notary: principal,
  owner: principal,
  timestamp: uint,
  expiry: uint,
  metadata: string-ascii 256,
  revoked: bool,
  witnesses: list of principals (max 5)
}
```

**Authorized Notaries**
```clarity
{
  active: bool,
  total-notarizations: uint,
  registration-time: uint,
  license-number: string-ascii 64
}
```

**Notary Reputation**
```clarity
{
  score: uint (0-100),
  total-votes: uint
}
```

## Usage Guide

### For Notaries

**1. Register as a Notary**
```clarity
(contract-call? .notary-contract register-notary "LICENSE-12345")
```

**2. Notarize a Document**
```clarity
(contract-call? .notary-contract notarize-document
  0x1234... ;; document hash (32 bytes)
  'SP2J6ZY... ;; document owner
  u52560 ;; expiry in blocks (~1 year)
  "Legal Contract - Sales Agreement" ;; metadata
  (list 'SP2J6ZY... 'SP3FBR...) ;; witnesses
)
```

### For Document Owners

**1. Verify Your Document**
```clarity
(contract-call? .notary-contract verify-document 0x1234...)
```
Returns:
- `valid`: boolean (true if not revoked and not expired)
- `notary`: principal of certifying notary
- `timestamp`: block height when notarized
- `expiry`: block height when certification expires

**2. Extend Document Expiry**
```clarity
(contract-call? .notary-contract extend-expiry 
  0x1234... ;; document hash
  u26280 ;; additional blocks (~6 months)
)
```
Cost: 50% of notarization fee

**3. Revoke a Document**
```clarity
(contract-call? .notary-contract revoke-document 0x1234...)
```
Only callable by document owner or certifying notary

**4. Rate a Notary**
```clarity
(contract-call? .notary-contract rate-notary 
  'SP2J6ZY... ;; notary principal
  u85 ;; score (0-100)
)
```

### For Administrators

**1. Manage Notaries**
```clarity
;; Deactivate a notary
(contract-call? .notary-contract deactivate-notary 'SP2J6ZY...)

;; Reactivate a notary
(contract-call? .notary-contract reactivate-notary 'SP2J6ZY...)
```

**2. Update Fees**
```clarity
(contract-call? .notary-contract update-notarization-fee u2000000)
```

**3. Configure Expiry Limits**
```clarity
(contract-call? .notary-contract update-max-expiry u105120) ;; ~2 years
```

**4. Pause/Resume Contract**
```clarity
(contract-call? .notary-contract toggle-contract-status)
```

**5. Withdraw Collected Fees**
```clarity
(contract-call? .notary-contract withdraw-fees 
  u5000000 ;; amount in microSTX
  'SP2J6ZY... ;; recipient
)
```

## Read-Only Functions

Query contract data without transactions:

```clarity
;; Get document information
(contract-call? .notary-contract get-document-info 0x1234...)

;; Check if document is valid
(contract-call? .notary-contract is-document-valid 0x1234...)

;; Get notary information
(contract-call? .notary-contract get-notary-info 'SP2J6ZY...)

;; Get notary reputation
(contract-call? .notary-contract get-notary-reputation 'SP2J6ZY...)

;; Get user's document count
(contract-call? .notary-contract get-user-document-count 'SP2J6ZY...)

;; Get specific user document
(contract-call? .notary-contract get-user-document 'SP2J6ZY... u0)

;; Get current fee
(contract-call? .notary-contract get-notarization-fee)

;; Get total notarizations
(contract-call? .notary-contract get-total-notarizations)

;; Check contract status
(contract-call? .notary-contract get-contract-status)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Function restricted to contract owner |
| u101 | `err-not-found` | Document or notary not found |
| u102 | `err-already-exists` | Document already notarized or notary already registered |
| u103 | `err-unauthorized` | Caller lacks permission or contract paused |
| u104 | `err-invalid-notary` | Notary not authorized or inactive |
| u105 | `err-expired` | Document certification has expired |
| u106 | `err-revoked` | Document has been revoked |
| u107 | `err-invalid-fee` | Fee amount is invalid |
| u108 | `err-invalid-input` | Input data validation failed |
| u109 | `err-invalid-expiry` | Expiry period exceeds maximum allowed |

## Security Considerations

1. **Document Hashes**: Always use SHA-256 (32 bytes) for document hashing
2. **Private Keys**: Never share notary or owner private keys
3. **Fee Payments**: Ensure sufficient STX balance before notarization
4. **Expiry Planning**: Set appropriate expiry periods for document types
5. **Witness Selection**: Choose trustworthy witnesses for legal validity
6. **Metadata Privacy**: Avoid including sensitive information in metadata

## Best Practices

### For Notaries
- Verify document authenticity off-chain before notarization
- Maintain professional standards and accurate records
- Respond promptly to revocation requests
- Build reputation through quality service

### For Document Owners
- Store original documents securely
- Keep backup of document hashes
- Monitor expiry dates and extend when necessary
- Rate notaries honestly to maintain system integrity

### For Developers
- Always validate document hashes before querying
- Implement proper error handling for all contract calls
- Cache read-only data to minimize blockchain queries
- Test thoroughly on testnet before mainnet deployment

## Deployment

1. Deploy contract to Stacks blockchain
2. Contract owner is set to deployer's address
3. Initial fee: 1 STX (1,000,000 microSTX)
4. Max expiry: ~1 year (52,560 blocks)
5. Contract starts in active state

## Testing

```bash
# Run Clarity tests
clarinet test

# Check contract for errors
clarinet check

# Deploy to testnet
clarinet deploy --testnet
```
