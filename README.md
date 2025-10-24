# Freelance Payment Escrow

A trustless freelancer marketplace built on Stacks blockchain that protects both clients and workers through milestone-based escrow payments.

## Overview

This decentralized platform provides a secure environment for freelance transactions by holding client funds in escrow and releasing them based on milestone completion. The system ensures fair treatment for both parties while maintaining transparency and accountability throughout the project lifecycle.

## Key Features

### Escrow Protection
- **Secure Fund Holding**: Client funds are locked in smart contracts upon project agreement
- **Milestone-Based Releases**: Payments are structured into clearly defined deliverables
- **Automatic Release**: Funds transfer to freelancers upon approval or review period expiration
- **Dispute Handling**: Fair resolution process for contested work
- **Partial Payments**: Support for completed portions of disputed projects
- **Multi-Party Projects**: Fund distribution among multiple freelancers

### Reputation System
- **Two-Way Reviews**: Both clients and freelancers can rate each other
- **Skill Verification**: Portfolio showcases and test project completions
- **Weighted Scoring**: Recent performance weighted more heavily in reputation calculations
- **Project Outcomes**: Detailed tracking of completion rates and timeline adherence
- **Skill Endorsements**: Verified endorsements from completed projects
- **Anti-Manipulation**: Detection and prevention of fake reviews

### Additional Capabilities
- Multi-currency support with stablecoin options
- Time tracking integration
- Invoice generation for tax compliance
- Professional arbitrator network for disputes
- Recommendation algorithms for client-freelancer matching

## Smart Contracts

### project-escrow
Manages the escrow lifecycle for freelance projects including fund holding, milestone payments, dispute resolution, and multi-party distributions.

### reputation-engine
Tracks and calculates reputation scores for all platform participants based on project outcomes, reviews, skill endorsements, and verified achievements.

## Technology Stack

- **Blockchain**: Stacks (Bitcoin Layer)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for transactions

### Installation

```bash
git clone <repository-url>
cd freelance-payment-escrow
npm install
```

### Testing

```bash
clarinet check
clarinet test
```

### Deployment

```bash
clarinet deploy
```

## Project Structure

```
freelance-payment-escrow/
├── contracts/
│   ├── project-escrow.clar
│   └── reputation-engine.clar
├── tests/
├── settings/
├── Clarinet.toml
└── package.json
```

## Usage

### For Clients
1. Create project with defined milestones and terms
2. Deposit funds into escrow contract
3. Review and approve completed milestones
4. Release payments or initiate disputes if needed
5. Provide ratings and reviews upon project completion

### For Freelancers
1. Browse available projects matching skills
2. Submit proposals with portfolio evidence
3. Complete milestone deliverables
4. Submit work for client approval
5. Receive payment upon milestone acceptance
6. Build reputation through successful completions

## Security Considerations

- All funds held in audited smart contracts
- Multi-signature support for large transactions
- Time-locked release mechanisms
- Dispute arbitration by verified third parties
- Immutable transaction history on blockchain

## Contributing

Contributions are welcome! Please read our contributing guidelines before submitting pull requests.

## License

MIT License

## Contact

For questions and support, please open an issue in the repository.

## Disclaimer

This is experimental software. Use at your own risk. Always test thoroughly before using with real funds.
