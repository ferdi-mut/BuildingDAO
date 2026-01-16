# BuildingDAO

Apartment governance protocol for resident participation in building management decisions through token-weighted voting and shared treasury fund allocation.

## Overview

BuildingDAO is a decentralized autonomous organization (DAO) smart contract built on the Stacks blockchain using the Clarity programming language. It enables apartment building residents to collectively manage building affairs through a transparent, token-weighted governance system. Residents can create proposals for fund allocation, vote on building decisions, and execute approved proposals to disburse treasury funds.

## Features

### Resident Management
- Contract owner can register new residents with unique unit numbers
- Each resident receives governance tokens upon registration
- Residents can be deactivated by the contract owner
- Active/inactive status tracking for access control

### Governance Token System
- Native fungible token (`governance-token`) for voting power
- Token-weighted voting (more tokens = more voting power)
- Residents can transfer tokens to other active residents
- Total supply tracking for quorum calculations

### Proposal System
- Active residents can create proposals requesting treasury funds
- Proposals include title, description, requested amount, and recipient
- Configurable voting duration (default: ~7 days / 1008 blocks)
- Four proposal states: Active, Passed, Rejected, Executed

### Voting Mechanism
- Token-weighted voting where vote power equals token balance
- One vote per resident per proposal
- Support for both "for" and "against" votes
- 30% quorum requirement for proposal validity
- Simple majority required for passage

### Treasury Management
- Residents can contribute STX to the shared treasury
- Funds are held in the contract
- Passed proposals can disburse funds to designated recipients
- Balance tracking and validation before disbursements

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Clarity Version | 3 |
| Voting Duration | 1008 blocks (~7 days) |
| Quorum Percentage | 30% |
| Token Type | Fungible Token (SIP-010 compatible) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller is not authorized for this action |
| u101 | ERR-NOT-RESIDENT | Caller is not a registered/active resident |
| u102 | ERR-PROPOSAL-NOT-FOUND | Proposal ID does not exist |
| u103 | ERR-PROPOSAL-EXPIRED | Voting period has ended |
| u104 | ERR-PROPOSAL-NOT-ACTIVE | Proposal is not in active state |
| u105 | ERR-ALREADY-VOTED | Caller has already voted on this proposal |
| u106 | ERR-INSUFFICIENT-TOKENS | Caller has no tokens to vote with |
| u107 | ERR-INVALID-AMOUNT | Invalid amount specified (zero or negative) |
| u108 | ERR-INSUFFICIENT-TREASURY | Treasury lacks sufficient funds |
| u109 | ERR-PROPOSAL-NOT-PASSED | Proposal did not pass voting |
| u110 | ERR-ALREADY-EXECUTED | Proposal has already been executed |
| u111 | ERR-VOTING-NOT-ENDED | Voting period has not ended yet |
| u112 | ERR-ALREADY-RESIDENT | Address is already registered as resident |

### Proposal Status Codes

| Code | Status | Description |
|------|--------|-------------|
| u1 | STATUS-ACTIVE | Proposal is open for voting |
| u2 | STATUS-PASSED | Proposal passed and awaits execution |
| u3 | STATUS-REJECTED | Proposal was rejected |
| u4 | STATUS-EXECUTED | Proposal was executed successfully |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for deployment)
- Node.js 16+ (optional, for testing frameworks)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/BuildingDAO.git
cd BuildingDAO
```

2. Install Clarinet (if not already installed):
```bash
# macOS
brew install clarinet

# Linux/Windows
# Visit https://github.com/hirosystems/clarinet/releases
```

3. Verify installation:
```bash
cd BuildingDAO_contract
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Registering a Resident (Contract Owner Only)

```clarity
;; Register resident at unit 101 with 100 governance tokens
(contract-call? .BuildingDAO register-resident
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
    "101"
    u100)
```

### Contributing to Treasury

```clarity
;; Contribute 1000 microSTX to the building treasury
(contract-call? .BuildingDAO contribute-to-treasury u1000000)
```

### Creating a Proposal

```clarity
;; Create a proposal to fund lobby renovation
(contract-call? .BuildingDAO create-proposal
    "Lobby Renovation"
    u"Proposal to renovate the main lobby with new flooring and lighting fixtures"
    u500000000  ;; 500 STX in microSTX
    'ST1RECIPIENT...)
```

### Voting on a Proposal

```clarity
;; Vote in favor of proposal #1
(contract-call? .BuildingDAO vote u1 true)

;; Vote against proposal #1
(contract-call? .BuildingDAO vote u1 false)
```

### Finalizing a Proposal

```clarity
;; Finalize proposal #1 after voting period ends
(contract-call? .BuildingDAO finalize-proposal u1)
```

### Executing a Passed Proposal

```clarity
;; Execute proposal #1 to disburse funds
(contract-call? .BuildingDAO execute-proposal u1)
```

### Querying Contract State

```clarity
;; Get proposal details
(contract-call? .BuildingDAO get-proposal u1)

;; Get resident information
(contract-call? .BuildingDAO get-resident 'ST1...)

;; Check treasury balance
(contract-call? .BuildingDAO get-treasury-balance)

;; Get voting power percentage
(contract-call? .BuildingDAO get-voting-power 'ST1...)

;; Check if voting is active for a proposal
(contract-call? .BuildingDAO is-voting-active u1)
```

## Contract Functions Documentation

### Public Functions

#### `register-resident`
```clarity
(define-public (register-resident (resident principal) (unit-number (string-ascii 10)) (initial-tokens uint)))
```
Registers a new resident in the DAO. Only callable by the contract owner.

**Parameters:**
- `resident`: Principal address of the new resident
- `unit-number`: Apartment unit identifier (max 10 ASCII characters)
- `initial-tokens`: Number of governance tokens to mint for the resident

**Returns:** `(ok true)` on success

---

#### `deactivate-resident`
```clarity
(define-public (deactivate-resident (resident principal)))
```
Deactivates a resident, removing their ability to participate. Only callable by contract owner.

**Parameters:**
- `resident`: Principal address of the resident to deactivate

**Returns:** `(ok true)` on success

---

#### `contribute-to-treasury`
```clarity
(define-public (contribute-to-treasury (amount uint)))
```
Allows residents to contribute STX to the shared treasury.

**Parameters:**
- `amount`: Amount of microSTX to contribute

**Returns:** `(ok true)` on success

---

#### `create-proposal`
```clarity
(define-public (create-proposal (title (string-ascii 100)) (description (string-utf8 500)) (amount-requested uint) (recipient principal)))
```
Creates a new proposal for treasury fund allocation.

**Parameters:**
- `title`: Proposal title (max 100 ASCII characters)
- `description`: Detailed description (max 500 UTF-8 characters)
- `amount-requested`: Amount of microSTX requested
- `recipient`: Address to receive funds if proposal passes

**Returns:** `(ok proposal-id)` with the new proposal ID

---

#### `vote`
```clarity
(define-public (vote (proposal-id uint) (vote-for bool)))
```
Casts a vote on an active proposal using the caller's full token balance as voting weight.

**Parameters:**
- `proposal-id`: ID of the proposal to vote on
- `vote-for`: `true` to vote in favor, `false` to vote against

**Returns:** `(ok true)` on success

---

#### `finalize-proposal`
```clarity
(define-public (finalize-proposal (proposal-id uint)))
```
Finalizes a proposal after the voting period ends, determining pass/reject status.

**Parameters:**
- `proposal-id`: ID of the proposal to finalize

**Returns:** `(ok true)` on success

---

#### `execute-proposal`
```clarity
(define-public (execute-proposal (proposal-id uint)))
```
Executes a passed proposal, transferring requested funds to the recipient.

**Parameters:**
- `proposal-id`: ID of the passed proposal to execute

**Returns:** `(ok true)` on success

---

#### `transfer-tokens`
```clarity
(define-public (transfer-tokens (amount uint) (recipient principal)))
```
Transfers governance tokens between active residents.

**Parameters:**
- `amount`: Number of tokens to transfer
- `recipient`: Address of the receiving resident

**Returns:** `(ok true)` on success

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-proposal` | `proposal-id: uint` | `(optional {...})` | Returns proposal details |
| `get-resident` | `resident: principal` | `(optional {...})` | Returns resident information |
| `get-vote` | `proposal-id: uint, voter: principal` | `(optional {...})` | Returns vote details |
| `get-treasury-balance` | none | `uint` | Returns current treasury balance |
| `get-proposal-count` | none | `uint` | Returns total number of proposals |
| `get-total-residents` | none | `uint` | Returns count of active residents |
| `get-token-balance` | `account: principal` | `uint` | Returns token balance for address |
| `get-total-supply` | none | `uint` | Returns total governance token supply |
| `is-voting-active` | `proposal-id: uint` | `bool` | Checks if proposal voting is active |
| `get-voting-power` | `account: principal` | `uint` | Returns voting power as percentage |

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd BuildingDAO_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your Clarinet.toml with testnet settings:
```toml
[network]
name = "testnet"
```

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Apply deployment:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet first

2. Generate mainnet deployment:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Apply deployment with your mainnet wallet:
```bash
clarinet deployments apply --mainnet
```

## Security Notes

### Access Control
- The contract owner (deployer) has exclusive rights to register and deactivate residents
- Only active residents can create proposals, vote, and contribute to treasury
- Token transfers are restricted to active residents only

### Voting Security
- Each resident can only vote once per proposal
- Votes are weighted by token balance at time of voting
- Voting period is enforced by block height, not timestamps
- 30% quorum prevents low-participation manipulation

### Treasury Protection
- Proposals cannot request more than current treasury balance
- Funds are only disbursed after proposal passes and is explicitly executed
- Double-execution is prevented by tracking execution status

### Known Considerations

1. **Contract Owner Centralization**: The contract owner has significant power over resident management. Consider implementing multi-sig or time-locked admin functions for production deployments.

2. **Token Distribution**: Initial token distribution affects voting power concentration. Design fair distribution mechanisms based on unit size, ownership stake, or equal allocation.

3. **Quorum Gaming**: With 30% quorum, coordinated voting by token holders with >30% supply could pass proposals. Adjust quorum percentage based on expected participation rates.

4. **Block Time Variability**: Voting duration is measured in blocks (~10 minutes each), which may vary. Consider this when communicating deadlines to residents.

5. **No Vote Delegation**: Current implementation does not support vote delegation. Residents must vote directly.

6. **Immutable Proposals**: Once created, proposals cannot be modified or cancelled. Consider adding cancellation functionality for the proposer.

## Project Structure

```
BuildingDAO/
├── README.md
├── .gitignore
└── BuildingDAO_contract/
    ├── Clarinet.toml
    ├── contracts/
    │   └── BuildingDAO.clar
    ├── tests/
    └── .cache/
```

## License

This project is provided as-is for educational and development purposes. Review and customize security measures before production deployment.

## Contributing

Contributions are welcome. Please ensure all changes include appropriate tests and documentation updates.
