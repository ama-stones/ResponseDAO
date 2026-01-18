# ResponseDAO

Emergency response voting contract for time-critical decision-making featuring accelerated voting windows and oracle-verified crisis authorization.

## Overview

ResponseDAO is a Clarity smart contract built for the Stacks blockchain that enables decentralized organizations to make rapid decisions during emergencies. The contract implements a multi-tier voting system where voting windows automatically compress based on crisis severity levels verified by trusted oracles.

## Features

### Core Capabilities

- **Multi-Tier Crisis Response**: Four distinct crisis levels (0-3) that progressively reduce voting windows from 24 hours down to 1 hour
- **Oracle-Verified Crisis Activation**: Trusted oracles can activate, escalate, and deactivate crisis modes
- **Weighted Voting Power**: Members have configurable voting power for proportional representation
- **Quorum-Based Governance**: Different quorum thresholds for standard (50%) and crisis (30%) proposals
- **Proposal Lifecycle Management**: Complete workflow from creation through voting, finalization, and execution

### Voting Windows

| Crisis Level | Window Duration | Approximate Time |
|-------------|-----------------|------------------|
| 0 (Standard) | 144 blocks | ~24 hours |
| 1 (Accelerated) | 36 blocks | ~6 hours |
| 2 (Emergency) | 12 blocks | ~2 hours |
| 3 (Critical) | 6 blocks | ~1 hour |

*Note: Block times are based on Stacks' approximately 10-minute block interval*

### Proposal States

- `ACTIVE (1)`: Voting is open
- `PASSED (2)`: Proposal approved by members
- `REJECTED (3)`: Proposal voted down
- `EXECUTED (4)`: Proposal has been executed
- `EXPIRED (5)`: Quorum not met within voting window

## Technical Specifications

| Attribute | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Standard Quorum | 50% |
| Crisis Quorum | 30% |
| Max Title Length | 100 characters (ASCII) |
| Max Description Length | 500 characters (UTF-8) |
| Execution Data Buffer | 256 bytes |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/ResponseDAO.git
cd ResponseDAO
```

2. Install dependencies:
```bash
cd ResponseDAO_contract
npm install
```

3. Run tests:
```bash
clarinet test
```

4. Start local development console:
```bash
clarinet console
```

## Usage Examples

### Setting Up the DAO

```clarity
;; Add an authorized oracle
(contract-call? .ResponseDAO add-oracle 'ST1ORACLE...)

;; Add members with voting power
(contract-call? .ResponseDAO add-member 'ST1MEMBER1... u100)
(contract-call? .ResponseDAO add-member 'ST1MEMBER2... u50)
```

### Crisis Management (Oracle Functions)

```clarity
;; Activate crisis mode at level 2 for 100 blocks
(contract-call? .ResponseDAO activate-crisis u2 u100)

;; Escalate crisis level
(contract-call? .ResponseDAO escalate-crisis)

;; Deactivate crisis when resolved
(contract-call? .ResponseDAO deactivate-crisis)
```

### Creating and Voting on Proposals

```clarity
;; Create a standard proposal
(contract-call? .ResponseDAO create-proposal
    "Increase Emergency Fund"
    u"Allocate additional resources to emergency reserves"
    none)

;; Create emergency proposal (only during active crisis)
(contract-call? .ResponseDAO create-emergency-proposal
    "Immediate Response Authorization"
    u"Authorize emergency response team deployment"
    (some 0x01020304))

;; Vote on proposal (true = for, false = against)
(contract-call? .ResponseDAO vote u1 true)

;; Finalize proposal after voting ends
(contract-call? .ResponseDAO finalize-proposal u1)

;; Execute a passed proposal
(contract-call? .ResponseDAO execute-proposal u1)
```

### Reading Contract State

```clarity
;; Get proposal details
(contract-call? .ResponseDAO get-proposal u1)

;; Check crisis state
(contract-call? .ResponseDAO get-crisis-state)

;; Get member information
(contract-call? .ResponseDAO get-member 'ST1MEMBER...)

;; Get proposal result summary
(contract-call? .ResponseDAO get-proposal-result u1)
```

## Contract Functions Documentation

### Administrative Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `transfer-ownership` | `new-owner: principal` | Transfer contract ownership to a new address |
| `add-oracle` | `oracle: principal` | Authorize an oracle for crisis management |
| `remove-oracle` | `oracle: principal` | Revoke oracle authorization |
| `add-member` | `member: principal, voting-power: uint` | Add a new DAO member with voting power |
| `remove-member` | `member: principal` | Remove a member from the DAO |
| `update-voting-power` | `member: principal, new-power: uint` | Modify a member's voting power |

### Oracle Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `activate-crisis` | `level: uint (1-3), duration: uint` | Activate crisis mode at specified level |
| `deactivate-crisis` | none | Deactivate crisis mode |
| `escalate-crisis` | none | Increase crisis level by 1 |

### Proposal Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-proposal` | `title, description, execution-data` | Create a standard proposal |
| `create-emergency-proposal` | `title, description, execution-data` | Create crisis-only proposal |
| `vote` | `proposal-id: uint, vote-for: bool` | Cast vote on active proposal |
| `finalize-proposal` | `proposal-id: uint` | Finalize proposal after voting period |
| `execute-proposal` | `proposal-id: uint` | Execute a passed proposal |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-proposal` | `proposal-id: uint` | Proposal details or none |
| `get-member` | `who: principal` | Member info or none |
| `get-vote` | `proposal-id, voter` | Vote record or none |
| `get-crisis-state` | none | Current crisis status |
| `get-current-voting-window` | none | Active voting window in blocks |
| `get-total-voting-power` | none | Sum of all member voting power |
| `get-proposal-count` | none | Total proposals created |
| `is-oracle` | `who: principal` | Boolean oracle status |
| `check-membership` | `who: principal` | Boolean membership status |
| `get-contract-owner` | none | Owner principal |
| `get-proposal-result` | `proposal-id: uint` | Detailed proposal outcome analysis |

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-PROPOSAL-NOT-FOUND | Invalid proposal ID |
| u102 | ERR-PROPOSAL-EXPIRED | Voting period has ended |
| u103 | ERR-PROPOSAL-NOT-ACTIVE | Proposal is not in active status |
| u104 | ERR-ALREADY-VOTED | Member has already voted |
| u105 | ERR-CRISIS-NOT-ACTIVE | Operation requires active crisis |
| u106 | ERR-INVALID-VOTING-WINDOW | Invalid voting window configuration |
| u107 | ERR-PROPOSAL-NOT-ENDED | Voting period still active |
| u108 | ERR-ALREADY-EXECUTED | Proposal already executed |
| u109 | ERR-QUORUM-NOT-MET | Insufficient participation |
| u110 | ERR-INVALID-CRISIS-LEVEL | Crisis level out of range (1-3) |
| u111 | ERR-ORACLE-NOT-AUTHORIZED | Caller not an authorized oracle |
| u112 | ERR-MEMBER-EXISTS | Member already registered |
| u113 | ERR-NOT-MEMBER | Address is not a member |
| u114 | ERR-ZERO-VOTING-POWER | Voting power must be greater than zero |

## Deployment Guide

### Testnet Deployment

1. Configure your Stacks testnet wallet in `settings/Devnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

3. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Ensure thorough testing on testnet
2. Update `settings/Mainnet.toml` with production configuration
3. Deploy with caution:
```bash
clarinet deploy --mainnet
```

### Post-Deployment Setup

1. Add initial oracles using `add-oracle`
2. Register founding members with `add-member`
3. Test with a non-critical proposal before relying on emergency features

## Security Considerations

### Access Control

- **Owner Functions**: Restricted to contract deployer; can be transferred
- **Oracle Functions**: Only authorized oracles can manage crisis states
- **Member Functions**: Proposal creation and voting require membership

### Critical Security Notes

1. **Oracle Trust**: Oracles have significant power to compress voting windows. Only authorize highly trusted entities.

2. **Crisis Level Escalation**: Crisis can only be escalated, not directly set to a lower level (except full deactivation). This prevents accidental or malicious de-escalation during active emergencies.

3. **Quorum Reduction**: Crisis proposals require only 30% quorum vs 50% for standard proposals. This trade-off enables faster decisions but requires careful oracle management.

4. **Vote Finality**: Votes cannot be changed once cast. Members should verify their vote before submission.

5. **Execution Data**: The `execution-data` buffer is stored but not automatically executed. Integration with external contracts requires additional implementation.

6. **Block Time Variability**: Voting windows are block-based. Actual time may vary from estimates during network congestion.

### Recommendations

- Implement multi-sig for oracle management in production
- Conduct thorough security audits before mainnet deployment
- Establish off-chain monitoring for crisis activations
- Document emergency procedures for oracle operators
- Consider time-locks for ownership transfers

## Project Structure

```
ResponseDAO/
├── README.md
├── .gitignore
└── ResponseDAO_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── ResponseDAO.clar
    ├── tests/
    └── settings/
```

## Testing

Run the test suite:
```bash
cd ResponseDAO_contract
npm test
```

Run with coverage:
```bash
clarinet test --coverage
```

## License

This project is open source. See the repository for license details.

## Contributing

Contributions are welcome. Please submit issues and pull requests through the project repository.
