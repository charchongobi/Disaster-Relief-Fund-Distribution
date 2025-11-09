# 🚨 Disaster Relief Fund Distribution Smart Contract

A comprehensive smart contract built on Stacks blockchain to manage disaster relief funds with transparency, accountability, and efficient distribution to verified beneficiaries.

## 🌟 Features

### 💰 Fund Management
- **Create Funds**: Launch targeted disaster relief campaigns with specific goals and time limits
- **Transparent Tracking**: Real-time monitoring of raised amounts and distribution progress
- **Time-based Expiration**: Built-in expiration system to ensure timely fund deployment

### 👥 Donation System
- **Multiple Donations**: Support repeat donations from the same donor
- **Donor Statistics**: Track individual and aggregate donation metrics
- **Secure Transfers**: Automated STX transfers with smart contract escrow

### 🔒 Beneficiary Verification
- **Registration Process**: Two-step beneficiary onboarding (registration + verification)
- **Admin System**: Delegated administrative permissions for verification and distribution
- **Verification Data**: Store verification information for audit purposes

### 📊 Distribution Control
- **Allocation Management**: Set specific allocation amounts per beneficiary
- **Prevention of Double Distribution**: Built-in safeguards against duplicate payments
- **Transparent Distribution**: Full audit trail of all fund movements

## 🏗️ Contract Architecture

### 📋 Data Maps
- `funds`: Core fund information and metadata
- `donations`: Individual donation records
- `beneficiaries`: Beneficiary registration and verification data
- `fund-donations-total`: Aggregated donation statistics per fund
- `donor-stats`: Individual donor contribution tracking
- `fund-admin`: Administrative permission management

### ⚡ Core Functions

#### 🆕 Fund Creation
```clarity
(create-fund title description target-amount duration-blocks)
```
Creates a new disaster relief fund with specified parameters.

#### 💸 Donations
```clarity
(donate-to-fund fund-id amount)
```
Allows users to donate STX to active funds before expiration.

#### 👤 Beneficiary Management
```clarity
(register-beneficiary fund-id beneficiary verification-data)
(verify-beneficiary fund-id beneficiary allocation-amount)
```
Two-step process for beneficiary onboarding and verification.

#### 🏦 Fund Distribution
```clarity
(distribute-funds fund-id beneficiary)
```
Transfers allocated amounts to verified beneficiaries.

#### 🔧 Administrative Functions
```clarity
(add-fund-admin fund-id admin can-verify can-distribute)
(deactivate-fund fund-id)
```
Manage fund administrators and fund lifecycle.

## 🚀 Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### 🔧 Setup
1. Clone the repository
```bash
git clone <repository-url>
cd Disaster-Relief-Fund-Distribution
```

2. Check contract compilation
```bash
clarinet check
```

3. Run tests (if available)
```bash
clarinet test
```

## 📝 Usage Examples

### Creating a Fund
```clarity
;; Create a flood relief fund for 30 days (assuming ~144 blocks/day)
(contract-call? .disaster-relief-fund-distribution create-fund 
  "Flood Relief 2024" 
  "Emergency fund for flood victims in affected areas" 
  u1000000000 ;; 1000 STX target
  u4320)      ;; 30 days in blocks
```

### Making a Donation
```clarity
;; Donate 10 STX to fund ID 1
(contract-call? .disaster-relief-fund-distribution donate-to-fund u1 u10000000)
```

### Registering a Beneficiary
```clarity
;; Register a beneficiary with verification data
(contract-call? .disaster-relief-fund-distribution register-beneficiary 
  u1 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  "ID: 12345, Location: District A, Damage Assessment: Complete")
```

## 🔍 Read-Only Functions

### 📊 Fund Information
- `get-fund-details(fund-id)`: Get complete fund information
- `get-fund-donation-stats(fund-id)`: Get aggregated donation statistics
- `get-contract-stats()`: Get overall contract statistics

### 👥 User Information
- `get-donation-details(fund-id, donor)`: Get individual donation history
- `get-beneficiary-details(fund-id, beneficiary)`: Get beneficiary status
- `get-donor-stats(donor)`: Get donor's overall contribution statistics

### 🔐 Administrative
- `is-fund-admin(fund-id, admin)`: Check administrative permissions

## 🛡️ Security Features

### ✅ Access Control
- Fund creators have full administrative rights
- Delegated admin system with granular permissions
- Beneficiary verification requirements before distribution

### 🔒 Safety Measures
- Prevention of double distribution to same beneficiary
- Fund expiration checks for donations
- Amount validation for all transactions
- Admin-only verification and distribution controls

## 🚨 Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | ERR-UNAUTHORIZED | Caller lacks required permissions |
| u101 | ERR-NOT-FOUND | Requested resource not found |
| u102 | ERR-ALREADY-EXISTS | Resource already exists |
| u103 | ERR-INSUFFICIENT-FUNDS | Not enough funds for operation |
| u104 | ERR-INVALID-AMOUNT | Invalid amount specified |
| u105 | ERR-FUND-INACTIVE | Fund is not active |
| u106 | ERR-ALREADY-DISTRIBUTED | Funds already distributed to beneficiary |
| u107 | ERR-NOT-ELIGIBLE | Beneficiary not eligible for distribution |
| u108 | ERR-FUND-EXPIRED | Fund has passed its expiration date |


## 📄 License

This project is open source and available under the [MIT License](LICENSE).



## 🙏 Acknowledgments

Built for disaster relief organizations and communities worldwide. Together, we can make disaster response more transparent and efficient.

---
