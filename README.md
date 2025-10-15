# SME Credit Rating System (Credix)

A trustless, blockchain-based credit rating system for Small and Medium Enterprises (SMEs) that provides transparent, immutable credit scorecards without relying on traditional credit agencies.

## Overview

The SME Credit Rating System is a decentralized application built on the Stacks blockchain using Clarity smart contracts. It enables SMEs to build verifiable credit histories through on-chain activities, providing lenders and partners with trustless access to credit assessments.

## Features

### Core Functionality
- **SME Registration**: Companies can register their business profiles on-chain
- **Transaction Tracking**: Automatic recording of payment history and financial activities
- **Credit Scoring**: Algorithm-based rating calculation using multiple metrics
- **Trustless Verification**: No central authority needed for score validation
- **Transparent History**: Immutable record of all credit-related activities
- **Risk Assessment**: Multi-factor analysis for comprehensive creditworthiness evaluation

### Smart Contract Architecture

The system consists of two main smart contracts:

#### 1. Credit Registry Contract (`credit-registry.clar`)
- SME profile registration and management
- Transaction history recording
- Payment tracking and verification
- Business metadata storage
- Credit event logging

#### 2. Rating Calculator Contract (`rating-calculator.clar`)
- Credit score computation algorithms
- Risk factor analysis
- Rating updates and maintenance
- Score history tracking
- Creditworthiness assessments

## How It Works

1. **Registration**: SMEs register their business by providing basic information
2. **Activity Tracking**: On-chain transactions and payments are automatically recorded
3. **Score Calculation**: The system calculates credit scores based on multiple factors:
   - Payment history and timeliness
   - Transaction volume and frequency
   - Account age and stability
   - Default history
   - Liquidity indicators

4. **Rating Updates**: Scores are updated in real-time as new data becomes available
5. **Verification**: Any party can verify an SME's credit rating through the blockchain

## Credit Rating Metrics

- **Payment History (40%)**: On-time payments, late payments, defaults
- **Credit Utilization (30%)**: Amount of credit used vs. available credit
- **Account Age (15%)**: Length of credit history and account stability  
- **Transaction Volume (10%)**: Frequency and size of business transactions
- **Risk Factors (5%)**: Industry-specific and economic indicators

## Rating Scale

- **AAA (900-1000)**: Exceptional creditworthiness
- **AA (800-899)**: Very good credit quality
- **A (700-799)**: Good credit quality
- **BBB (600-699)**: Adequate credit quality
- **BB (500-599)**: Below average credit quality
- **B (400-499)**: Poor credit quality
- **CCC (300-399)**: Very poor credit quality
- **CC (200-299)**: Extremely poor credit quality
- **C (100-199)**: Default imminent
- **D (0-99)**: Default

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
# Clone the project
git clone [repository-url]
cd sme-credit-rating

# Install dependencies
npm install

# Check contracts
clarinet check

# Run tests
npm test
```

### Contract Deployment
```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Usage Examples

### Register an SME
```clarity
(contract-call? .credit-registry register-sme 
    "My Company Ltd" 
    "Technology" 
    u1000000 ;; annual revenue in micro-STX
    "email@company.com")
```

### Record a Payment
```clarity
(contract-call? .credit-registry record-payment 
    tx-sender 
    u50000 ;; amount in micro-STX
    true ;; on-time payment
)
```

### Get Credit Rating
```clarity
(contract-call? .rating-calculator get-credit-rating tx-sender)
```

## API Reference

### Credit Registry Functions
- `register-sme`: Register a new SME profile
- `record-payment`: Record payment transactions
- `update-business-info`: Update company information
- `get-sme-profile`: Retrieve SME profile data
- `record-credit-event`: Log credit-related events

### Rating Calculator Functions
- `calculate-credit-score`: Compute current credit score
- `get-credit-rating`: Get letter rating and score
- `update-rating`: Refresh credit rating calculation
- `get-payment-history`: Retrieve payment history metrics
- `get-risk-assessment`: Get comprehensive risk analysis

## Security Considerations

- All transactions are verified on-chain
- Smart contracts are immutable once deployed
- Access controls prevent unauthorized data modification
- Cryptographic verification ensures data integrity
- Transparent algorithms prevent gaming

## Development

### Contract Structure
```
contracts/
├── credit-registry.clar    # Main SME registration and tracking
└── rating-calculator.clar  # Credit scoring and rating logic

tests/
├── credit-registry_test.ts # Unit tests for credit registry
└── rating-calculator_test.ts # Unit tests for rating calculator
```

### Testing
Run the test suite to verify contract functionality:
```bash
npm test
```

### Contributing
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## Roadmap

- [ ] Integration with external data sources
- [ ] Multi-chain support (Bitcoin layer)
- [ ] Advanced ML-based scoring algorithms
- [ ] Credit derivatives and financial products
- [ ] Mobile app interface
- [ ] API gateway for third-party integrations

## License

MIT License - see LICENSE file for details

## Support

For technical support or questions:
- GitHub Issues: [repository-url]/issues
- Documentation: [docs-url]
- Community: [discord/telegram-url]

---

Built with ❤️ using Clarity and the Stacks blockchain