# LottoFi - Lottery Escrow Pools 🎰

LottoFi is a transparent, decentralized lottery system built on Stacks blockchain using Clarity smart contracts. The system provides secure lottery pools with guaranteed payouts, transparent draws, and automated escrow management.

## 🎯 Core Features

### Lottery Pool Management
- **Create Pools**: Anyone can create lottery pools with custom parameters
- **Ticket Sales**: Participants can purchase tickets using STX tokens
- **Transparent Draws**: Provably fair random number generation for winners
- **Automated Payouts**: Winners receive payments automatically through escrow
- **Pool States**: Comprehensive state management (Open, Closed, Drawn, Completed)

### Security & Transparency
- **Escrow Protection**: All funds held securely until draw completion
- **Time-locked Operations**: Draws only occur after ticket sale periods end
- **Immutable Records**: All lottery activities recorded on-chain
- **Fair Distribution**: Transparent winner selection and prize distribution

## 📋 System Architecture

### Smart Contracts

1. **lottery-pool.clar** - Core lottery functionality
   - Pool creation and management
   - Ticket purchasing system
   - Random draw execution
   - Prize distribution mechanism

2. **lottery-manager.clar** - Administrative functions
   - Global system settings
   - Pool oversight and monitoring
   - Emergency controls
   - Statistics and reporting

## 🏗️ Pool Structure

### Pool Parameters
- **Entry Fee**: Cost per lottery ticket in STX
- **Max Participants**: Maximum number of tickets that can be sold
- **Duration**: Time period for ticket sales
- **Prize Structure**: How winnings are distributed

### Pool Lifecycle
1. **Created**: Pool is initialized with parameters
2. **Active**: Tickets can be purchased
3. **Closed**: Ticket sales ended, awaiting draw
4. **Drawn**: Winner selected, prizes distributed
5. **Completed**: All payouts processed

## 💰 Prize Distribution

### Winner Selection
- Cryptographically secure random number generation
- Transparent selection process
- Multiple prize tiers supported
- Guaranteed payout to winners

### Escrow Management
- All ticket sales held in contract escrow
- Funds only released after legitimate draw
- Creator fee deducted (configurable percentage)
- Remaining funds distributed to winners

## 🚀 Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing
- Basic understanding of Clarity smart contracts

### Installation
```bash
git clone <repository-url>
cd LottoFi
clarinet check
```

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy --network testnet
```

## 📝 Usage Examples

### Creating a Lottery Pool
```clarity
(contract-call? .lottery-pool create-pool u1000000 u100 u144) ;; 1 STX entry, 100 max participants, 24 hours
```

### Purchasing Tickets
```clarity
(contract-call? .lottery-pool buy-ticket u1) ;; Buy ticket for pool ID 1
```

### Drawing Winners
```clarity
(contract-call? .lottery-pool draw-winners u1) ;; Execute draw for pool ID 1
```

## 🔒 Security Considerations

### Smart Contract Security
- No cross-contract calls for simplified security model
- Comprehensive input validation
- Protection against common vulnerabilities
- Time-based access controls

### Fair Play Guarantees
- Provably random winner selection
- Transparent pool states
- Immutable draw results
- Automated payout system

## 📊 Pool States & Transitions

```
Created → Active → Closed → Drawn → Completed
    ↓        ↓        ↓       ↓        ↓
   Setup  Ticket   Sales   Draw    Payout
         Sales    End              Complete
```

## 🛠️ Development

### Contract Functions

#### Lottery Pool Contract
- `create-pool`: Initialize new lottery pool
- `buy-ticket`: Purchase lottery tickets
- `draw-winners`: Execute random draw
- `claim-prize`: Winners claim their prizes
- `get-pool-info`: Retrieve pool details

#### Lottery Manager Contract  
- `set-fee-percentage`: Configure creator fees
- `pause-system`: Emergency pause functionality
- `get-system-stats`: Retrieve platform statistics
- `validate-pool`: Pool validation logic

### Error Codes
- `u100`: Invalid pool parameters
- `u101`: Pool not found
- `u102`: Pool not active
- `u103`: Insufficient payment
- `u104`: Already purchased ticket
- `u105`: Draw not ready
- `u106`: Unauthorized access

## 📈 Platform Statistics

The system tracks:
- Total pools created
- Total tickets sold
- Total prize money distributed
- Active pools count
- Historical draw results

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Make changes
4. Test thoroughly with `clarinet test`
5. Submit pull request

## 📜 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Guide](https://docs.stacks.co/clarity/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet/)

---

Built with ❤️ on Stacks blockchain for transparent, fair lottery gaming.
