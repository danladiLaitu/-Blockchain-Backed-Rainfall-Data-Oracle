#  Blockchain-Backed Rainfall Data Oracle

## 📝 Overview

A decentralized oracle system that records verified rainfall data on the Bitcoin-backed blockchain using Clarity smart contracts. This solution provides tamper-proof rainfall data for farmers, researchers, and automated crop insurance systems.

## ✨ Key Features

- 🌡️ **IoT Sensor Integration**: Automated rainfall data submission from authorized sensors
- 📊 **Historical Data Queries**: Access aggregated rainfall data by region and date
- 🛡️ **Smart Insurance**: Automated crop insurance payouts based on drought/flood thresholds
- 🔒 **Tamper-Proof**: All data stored immutably on the blockchain
- 🌍 **Geographic Tracking**: Location-based data with latitude/longitude coordinates
- 🔄 **Sensor Lifecycle Management**: Flexible deactivation and reactivation of sensors for maintenance or replacement
- 🔧 **Sensor Calibration Tracking**: Automated calibration management to ensure sensor accuracy and reliability over time
- 🔍 **Peer Review System**: Decentralized validation of rainfall readings by trusted sensors

## 🚀 Quick Start

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Installation

1. Clone the repository:
```bash
git clone https://github.com/yourusername/Blockchain-Backed-Rainfall-Data-Oracle.git
cd Blockchain-Backed-Rainfall-Data-Oracle
```

2. Install dependencies:
```bash
npm install
```

3. Run tests:
```bash
clarinet test
```

## 📖 Usage Guide

### 🔧 For Contract Administrators

#### Register IoT Sensors
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle register-sensor 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 
  4521000  ;; latitude (45.21 degrees * 10000)
  -12345000 ;; longitude (-123.45 degrees * 10000) 
  "Oregon-Valley")
```

#### Set Weather Thresholds
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle set-thresholds
  u10   ;; drought threshold (10mm)
  u500) ;; flood threshold (500mm)
```

#### Deactivate Sensor
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle deactivate-sensor
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM) ;; sensor address
```

#### Reactivate Sensor
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle reactivate-sensor
#### Calibrate Sensor
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle calibrate-sensor
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; sensor address
  u2016)                                         ;; new calibration interval (2 weeks in blocks)
```
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM) ;; sensor address
```

### 🌧️ For IoT Sensors

#### Submit Rainfall Data
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle submit-rainfall-reading u25)
```

### 👨‍🌾 For Farmers

#### Create Insurance Policy
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle create-insurance-policy
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; farmer address
  "Oregon-Valley"                                ;; region
  u100000                                        ;; coverage amount (STX)
  u52560)                                        ;; duration (1 year in blocks)
```

#### File Insurance Claim
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle file-insurance-claim "drought")
```

### 📊 Query Historical Data

#### Get Specific Reading
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle get-rainfall-reading u1)
```

#### Get Daily Aggregate
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle get-daily-aggregate 
  u365   ;; date (block height / 144)
  "Oregon-Valley")
```

#### Check Contract Statistics
```clarity
#### Check Sensor Calibration
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle get-sensor-calibration
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM) ;; sensor address
```
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle get-contract-stats)
```

#### Check Sensor Status
```clarity
(contract-call? .Blockchain-Backed-Rainfall-Data-Oracle is-sensor-deactivated
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM) ;; sensor address
```

## 📋 Data Structures

### 🌧️ Rainfall Reading
- **sensor**: Principal address of the reporting sensor
- **timestamp**: Block height when recorded
- **rainfall-mm**: Rainfall amount in millimeters
- **latitude/longitude**: Geographic coordinates
- **region**: Area identifier
- **verified**: Data verification status

### 📈 Daily Aggregates
- **total-rainfall**: Sum of all readings for the day
- **reading-count**: Number of readings collected
- **average-rainfall**: Calculated average for the region

### 🛡️ Insurance Policy
- **farmer**: Policy holder address
- ✅ **Calibration Enforcement**: Sensors must be calibrated within specified intervals to submit data, ensuring ongoing accuracy
- **region**: Coverage area
- **coverage-amount**: Maximum payout in STX
- **premium-paid**: Insurance cost
- **start-date/end-date**: Policy validity period
- **active**: Policy status

## 🔐 Security Features

- ✅ **Authorization Controls**: Only registered sensors can submit data
- ✅ **Data Validation**: Rainfall values must be within realistic ranges (0-1000mm)
- ✅ **Owner-Only Functions**: Critical functions restricted to contract owner
- ✅ **Immutable Records**: All rainfall data permanently stored on blockchain
- ✅ **Sensor Lifecycle Security**: Deactivated sensors cannot submit data, preventing unauthorized access

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

Test individual functions:
```bash
clarinet console
```

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

- [ ] Sensor calibration dashboard
This project is licensed under the MIT License - see the LICENSE file for details.

## 🆘 Support

For questions and support:
- 📧 Create an issue in this repository
- 💬 Join our Discord community
- 📖 Check the Clarity documentation

## 🚀 Roadmap

- [ ] Mobile app for farmers
- [ ] Weather prediction integration
- [ ] Multi-chain deployment
- [ ] Advanced analytics dashboard
- [ ] Community governance features

---

Made with ❤️ for farmers worldwide 🌾
