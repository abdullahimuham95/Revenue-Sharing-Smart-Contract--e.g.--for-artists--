# 🎵 Revenue Sharing Smart Contract

A Clarity smart contract for automated revenue sharing and royalty distribution, perfect for artists, content creators, and collaborative projects on the Stacks blockchain.

## ✨ Features

- 🎨 **Artist Registration**: Register as an artist with custom revenue sharing settings
- 💰 **Revenue Pools**: Create and manage shared revenue pools for collaborative projects
- 👥 **Pool Membership**: Join revenue pools with specific share percentages
- 🔄 **Automatic Distribution**: Seamless distribution of earnings to pool members
- 📜 **Royalty Contracts**: Set up individual royalty agreements between parties
- 💸 **Easy Withdrawals**: Simple claiming mechanism for earned funds
- 🛡️ **Platform Fee**: Built-in platform fee system for sustainability
- 🔐 **Secure**: Comprehensive error handling and access control

## 🚀 Quick Start

### Prerequisites

- [Clarinet](https://docs.hiro.so/clarinet) installed
- Stacks wallet for testing

### Installation

```bash
git clone <your-repo>
cd revenue-sharing-smart-contract
clarinet console
```

## 📖 Usage Guide

### 🎨 Register as an Artist

```clarity
(contract-call? .revenue-sharing-smart-contract register-artist u1000)
```

Register with a revenue share percentage (out of 10000, so 1000 = 10%).

### 💰 Create a Revenue Pool

```clarity
(contract-call? .revenue-sharing-smart-contract create-revenue-pool "My Band Album")
```

Creates a new revenue pool for collaborative projects.

### 👥 Join a Revenue Pool

```clarity
(contract-call? .revenue-sharing-smart-contract join-revenue-pool u1 u2500)
```

Join pool #1 with 25% share (2500 out of 10000).

### 📜 Create Royalty Contract

```clarity
(contract-call? .revenue-sharing-smart-contract create-royalty-contract 'ST1BENEFICIARY u500)
```

Set up a 5% royalty contract with a beneficiary.

### 💸 Claim Earnings

```clarity
(contract-call? .revenue-sharing-smart-contract claim-pool-earnings u1)
```

Claim your earnings from pool #1.

### 🔄 Distribute Pool Revenue

```clarity
(contract-call? .revenue-sharing-smart-contract distribute-to-pool u1)
```

Distribute received funds to all pool members.

## 🔍 Read-Only Functions

### Get Artist Information
```clarity
(contract-call? .revenue-sharing-smart-contract get-artist-info 'ST1ARTIST)
```

### Get Pool Information
```clarity
(contract-call? .revenue-sharing-smart-contract get-pool-info u1)
```

### Get Pool Member Info
```clarity
(contract-call? .revenue-sharing-smart-contract get-pool-member-info u1 'ST1ARTIST)
```

### Get Royalty Contract
```clarity
(contract-call? .revenue-sharing-smart-contract get-royalty-contract u1)
```

## 🎯 Example Workflow

1. **🎨 Artists register**: Each collaborator registers with `register-artist`
2. **💰 Create pool**: Lead artist creates a revenue pool with `create-revenue-pool`
3. **👥 Join pool**: All collaborators join with their agreed percentages using `join-revenue-pool`
4. **💵 Receive payments**: Fans send STX to the contract
5. **🔄 Distribute**: Call `distribute-to-pool` to split the revenue
6. **💸 Claim**: Each artist claims their earnings with `claim-pool-earnings`

## ⚙️ Configuration

### Platform Fee
Default platform fee is 2.5% (250 out of 10000). Only contract owner can modify:

```clarity
(contract-call? .revenue-sharing-smart-contract set-platform-fee u300)
```

## 🛠️ Development

### Run Tests
```bash
clarinet test
```

### Check Contract
```bash
clarinet check
```

### Deploy Locally
```bash
clarinet integrate
```

## 📊 Data Structures

### Artists Map
- `active`: boolean
- `revenue_share`: uint (out of 10000)
- `total_earned`: uint
- `available_balance`: uint
- `joined_at`: uint (block height)

### Revenue Pools Map
- `creator`: principal
- `name`: string (max 100 chars)
- `total_shares`: uint
- `total_revenue`: uint
- `active`: boolean
- `created_at`: uint (block height)

### Pool Members Map
- `share_percentage`: uint (out of 10000)
- `total_earned`: uint
- `available_balance`: uint
- `joined_at`: uint (block height)

## ⚠️ Error Codes

- `u100`: Not contract owner
- `u101`: Not found
- `u102`: Already exists
- `u103`: Invalid percentage
- `u104`: Insufficient balance
- `u105`: Unauthorized
- `u106`: No beneficiaries
- `u107`: Invalid amount

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📄 License

This project is open source and available under the MIT License.

---

Made with ❤️ for the Stacks community 🔥
