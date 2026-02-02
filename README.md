## Overview

WorkDAO is a decentralized autonomous organization (DAO) designed for freelancer collaboration on the Stacks blockchain. It provides a trustless platform where clients can post jobs, freelancers can submit proposals, and work can be tracked and paid for transparently using smart contracts.

## Features

### Core Functionality

- **Job Posting**: Clients can create job listings with descriptions, budgets, and deadlines
- **Proposal System**: Freelancers submit proposals with their rates and timelines
- **Escrow Management**: Automatic fund escrow when jobs are accepted
- **Milestone Tracking**: Track project progress through defined milestones
- **Dispute Resolution**: DAO members can vote on dispute outcomes
- **Reputation System**: Build freelancer and client reputation scores
- **Payment Processing**: Automated payment release upon completion

### Key Benefits

- **Trustless Collaboration**: Smart contracts eliminate the need for intermediaries
- **Transparent Payments**: All transactions recorded on-chain
- **Fair Dispute Resolution**: Community-driven arbitration
- **Reputation Building**: Verifiable work history on the blockchain
- **Low Fees**: Direct peer-to-peer transactions reduce costs

## Architecture

The WorkDAO system consists of a single main contract that handles:

1. **Job Management**: Create, update, and close job postings
2. **Proposal Handling**: Submit, accept, and reject freelancer proposals
3. **Escrow Services**: Hold and release funds securely
4. **Milestone System**: Track and complete project milestones
5. **Dispute Management**: Handle conflicts between parties
6. **Reputation System**: Track user ratings and completed work

## Smart Contract Structure

### Data Structures

- **Jobs**: Stores job details including client, budget, status, and deadline
- **Proposals**: Tracks freelancer proposals for each job
- **Escrows**: Manages locked funds for accepted jobs
- **Milestones**: Tracks project progress checkpoints
- **Disputes**: Records and manages conflicts
- **User Profiles**: Maintains reputation and work history

### Key Functions

- `create-job`: Post a new job opportunity
- `submit-proposal`: Freelancer proposes for a job
- `accept-proposal`: Client accepts a freelancer's proposal
- `complete-milestone`: Mark a milestone as done
- `release-payment`: Transfer escrowed funds
- `raise-dispute`: Initiate conflict resolution
- `vote-on-dispute`: DAO members vote on disputes
- `rate-user`: Provide feedback after job completion

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone <repository-url>

# Navigate to project directory
cd workdao

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Start local devnet
clarinet integrate
```

## Usage Example

### 1. Client Posts a Job

```clarity
(contract-call? .workdao create-job 
  "Build DeFi Dashboard" 
  u5000000000 
  u30)
```

### 2. Freelancer Submits Proposal

```clarity
(contract-call? .workdao submit-proposal 
  u1 
  u4500000000 
  u25 
  "I have 5 years of experience...")
```

### 3. Client Accepts Proposal

```clarity
(contract-call? .workdao accept-proposal 
  u1 
  u1)
```

### 4. Complete Milestones & Release Payment

```clarity
(contract-call? .workdao complete-milestone u1 u1)
(contract-call? .workdao release-payment u1)
```

## Security Considerations

- All funds are held in smart contract escrow
- Only authorized parties can perform actions
- Time-locked disputes prevent premature withdrawals
- Multi-signature support for dispute resolution
- Comprehensive input validation

## Roadmap

- [ ] Multi-milestone payment splits
- [ ] Integration with Stacks NFTs for credentials
- [ ] Advanced reputation algorithms
- [ ] Team collaboration features
- [ ] Multi-currency support

## Contributing

Contributions are welcome! Please follow standard Git workflow and ensure all tests pass before submitting PRs.

## License

MIT License

## Contact

For questions or support, please open an issue on the GitHub repository.
