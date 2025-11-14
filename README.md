# Campus Asset Tracking

A decentralized registry system built on the Stacks blockchain for tracking school assets and equipment usage. This project provides transparent, immutable records of campus property ownership, borrowing, and returns.

## Overview

The Campus Asset Tracking system consists of two main smart contracts that work together to manage institutional assets:

1. **Asset Registry** - Maintains a comprehensive record of all campus assets
2. **Loan Management** - Handles the borrowing, returning, and approval workflow

## Features

### Asset Registry
- **Asset Registration**: Register new campus assets with detailed metadata
- **Ownership History**: Track complete ownership transfer history
- **Asset Details**: Store asset name, category, value, condition, and acquisition date
- **Asset Status**: Monitor asset availability and current state
- **Owner Management**: Assign and update asset ownership
- **Asset Lookup**: Query asset details by unique identifier

### Loan Management
- **Loan Requests**: Students and staff can request to borrow items
- **Approval Workflow**: Authorized administrators can approve or deny loan requests
- **Return Processing**: Track when items are returned and update status
- **Loan History**: Maintain complete borrowing history for each asset
- **Overdue Tracking**: Monitor loan periods and identify overdue items
- **Borrower Records**: Track borrowing patterns and compliance

## Smart Contracts

### asset-registry.clar
Manages the core asset database and ownership records. Key functions include:
- Registering new assets
- Updating asset information
- Transferring ownership
- Querying asset details
- Tracking asset condition and value

### loan-management.clar
Handles all borrowing transactions and approvals. Key functions include:
- Creating loan requests
- Approving/denying requests
- Processing returns
- Extending loan periods
- Querying loan status
- Generating borrowing reports

## Use Cases

- **Equipment Labs**: Track computers, microscopes, and lab equipment
- **Library Resources**: Manage books, tablets, and study materials
- **Sports Facilities**: Monitor sports equipment loans and returns
- **Audio/Visual**: Track projectors, cameras, and recording equipment
- **IT Department**: Manage laptops, chargers, and accessories

## Technical Details

### Built With
- **Clarity**: Smart contract language for Stacks blockchain
- **Clarinet**: Development environment and testing framework
- **Stacks Blockchain**: Layer-1 blockchain for Bitcoin

### Requirements
- Clarinet v2.0 or higher
- Node.js v16 or higher
- Git

## Getting Started

### Installation

```bash
# Clone the repository
git clone https://github.com/gracieeonah/campus-asset-tracking.git

# Navigate to project directory
cd campus-asset-tracking

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Open Clarinet console
clarinet console
```

### Testing

The project includes comprehensive test suites for both contracts:

```bash
# Run all tests
npm test

# Run specific test file
npm test tests/asset-registry.test.ts
npm test tests/loan-management.test.ts
```

## Contract Deployment

### Testnet Deployment

```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Usage Examples

### Registering an Asset

```clarity
(contract-call? .asset-registry register-asset
  "Laptop-2024-001"
  "Dell XPS 15"
  "Electronics"
  u150000
  "Excellent"
)
```

### Creating a Loan Request

```clarity
(contract-call? .loan-management create-loan-request
  "Laptop-2024-001"
  u604800  ;; 7 days in seconds
  "Need for research project"
)
```

### Approving a Loan

```clarity
(contract-call? .loan-management approve-loan
  u1  ;; loan-id
)
```

## Security Considerations

- Only authorized principals can register assets
- Loan approvals require administrator privileges
- Asset transfers are logged immutably
- Borrowing limits prevent abuse
- All transactions are transparent and auditable

## Project Structure

```
campus-asset-tracking/
├── contracts/
│   ├── asset-registry.clar
│   └── loan-management.clar
├── tests/
│   ├── asset-registry.test.ts
│   └── loan-management.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/improvement`)
3. Commit your changes (`git commit -m 'Add new feature'`)
4. Push to the branch (`git push origin feature/improvement`)
5. Open a Pull Request

## License

This project is open source and available under the MIT License.

## Support

For questions, issues, or suggestions:
- Open an issue on GitHub
- Contact the development team
- Review the documentation

## Roadmap

- [ ] Mobile app integration
- [ ] QR code asset tagging
- [ ] Automated overdue notifications
- [ ] Analytics dashboard
- [ ] Multi-campus support
- [ ] Integration with existing campus systems

## Acknowledgments

Built with Clarity on the Stacks blockchain, enabling secure and transparent asset management for educational institutions.
