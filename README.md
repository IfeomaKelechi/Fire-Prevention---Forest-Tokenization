A blockchain-based solution for proactive wildfire prevention through tokenized funding, satellite monitoring, and smart insurance contracts.

## 🚀 Overview

This smart contract enables communities and organizations to fund fire prevention projects through a tokenized system. It features:

- 🎯 **Tokenized Funding**: Fund fire prevention projects and earn Fire Prevention Tokens (FPT)
- 🛰️ **Satellite Integration**: Real-time monitoring through satellite data verification
- 🛡️ **Smart Insurance**: Automated payouts based on verified fire damage claims
- 💱 **Risk Credits Marketplace**: Trade fire-risk credits based on prevention efforts

## 📋 Core Features

### 🌟 Project Creation & Funding
- Create fire prevention projects with geographic coordinates and funding goals
- Fund projects and receive tokens based on risk assessment
- Automatic project status management (FUNDING → ACTIVE → VALIDATED → REWARDED)

### 🛡️ Insurance System
- Purchase coverage for active prevention projects
- Premium calculation based on risk scores and coverage duration
- Submit and process damage claims with satellite evidence

### 🏆 Risk Credits & Rewards
- Earn risk credits through project validation and successful prevention
- Trade credits between participants
- Reputation system for project validators

### 🚨 Emergency Response Fund
- Community-driven emergency funding for rapid fire response
- Contribute STX to build a collective emergency pool
- Owner-allocated funds for projects in FIRE_DETECTED status
- Transparent fund tracking and allocation

### 👥 Referral System
- Users can set a referrer to earn bonus tokens when funding projects
- Referrers receive 10% of the tokens minted to the funder
- Encourages community growth and participation in fire prevention efforts
- Self-contained feature that integrates seamlessly with existing funding mechanics

## 🛠️ Usage Instructions

### Creating a Prevention Project
```bash
clarinet console
(contract-call? .Fire-Prevention---Forest-Tokenization create-prevention-project 
  45000000    ; latitude (45.0 degrees * 1M for precision)
  -120000000  ; longitude (-120.0 degrees * 1M for precision)
  u1000       ; area in hectares
  u50000000   ; funding goal in microSTX
)
```

### Funding a Project
```bash
(contract-call? .Fire-Prevention---Forest-Tokenization fund-project 
  u1          ; project ID
  u10000000   ; amount in microSTX
)
```

### Purchasing Insurance
```bash
(contract-call? .Fire-Prevention---Forest-Tokenization purchase-insurance 
  u1      ; project ID
  u500000 ; coverage amount in microSTX
  u1440   ; duration in blocks (approximately 10 days)
)
```

### Submitting Fire Damage Claims
```bash
(contract-call? .Fire-Prevention---Forest-Tokenization submit-fire-damage-claim
  u1                                    ; policy ID
  u100000                              ; damage amount
  0x1234567890abcdef1234567890abcdef12345678 ; satellite evidence hash
)
```

### Contributing to Emergency Fund
```bash
(contract-call? .Fire-Prevention---Forest-Tokenization contribute-to-emergency-fund
  u50000000   ; amount in microSTX
)
```

### Allocating Emergency Funds
```bash
(contract-call? .Fire-Prevention---Forest-Tokenization allocate-emergency-funds
  u1          ; project ID
  u10000000   ; amount in microSTX
)
```

## 📊 Risk Assessment

The contract automatically calculates risk scores based on:
- 📍 **Geographic Location**: Higher risk for certain latitude ranges
- 🌿 **Area Size**: Larger areas contribute to higher risk scores
- 📈 **Base Risk**: Minimum risk threshold for all projects

## 💰 Tokenomics

- **Fire Prevention Token (FPT)**: ERC-20 compatible fungible token
- **Token Rewards**: Based on funding amount + risk multiplier
- **Insurance Premiums**: Calculated using risk score and coverage duration
- **Risk Credits**: Earned through validation and successful prevention

## 🔒 Security Features

- Owner-only functions for satellite data updates and claim processing
- Comprehensive input validation for coordinates and amounts
- Status-based access control for different contract phases
- Secure fund transfers with proper authorization checks

## 🧪 Testing

Run the test suite:
```bash
npm install
npm test
```

Watch for changes:
```bash
npm run test:watch
```

## 📈 Contract Statistics

Query contract data:
```bash
(contract-call? .Fire-Prevention---Forest-Tokenization get-total-projects)
(contract-call? .Fire-Prevention---Forest-Tokenization get-insurance-pool-balance)
(contract-call? .Fire-Prevention---Forest-Tokenization get-emergency-response-fund-balance)
(contract-call? .Fire-Prevention---Forest-Tokenization get-fire-risk-credits 'STXXXXXX...)
```

## 🌍 Environmental Impact

By incentivizing proactive fire prevention through blockchain technology, this system aims to:
- 🌱 Reduce wildfire damage and environmental destruction
- 💰 Create sustainable funding mechanisms for prevention efforts
- 🤝 Enable community collaboration on fire safety initiatives
- 📊 Provide transparent tracking of prevention investments and outcomes

---

*Built with Clarity on Stacks blockchain* ⚡
