# TeamFix

A decentralized protocol for scoring emergency response team effectiveness based on on-chain incident resolution times and performance metrics.

## Overview

TeamFix is a Clarity smart contract deployed on the Stacks blockchain that provides transparent, immutable tracking of emergency response team performance. The protocol calculates effectiveness scores based on response times and incident severity, creating an objective measure of team capabilities.

## Features

- **Team Registration**: Emergency response teams can register on-chain with unique identifiers
- **Incident Reporting**: Anyone can report incidents with severity levels (1-5 scale)
- **Incident Assignment**: Contract owner assigns reported incidents to active teams
- **Resolution Tracking**: Teams resolve incidents and earn scores based on performance
- **Effectiveness Scoring**: Algorithmic scoring based on response time and incident severity
- **Performance Analytics**: Track average response times, resolution rates, and historical performance
- **Team Management**: Activate/deactivate teams through administrative controls

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Max Score | 1000 |
| Base Score | 500 |
| Time Penalty Factor | 10 (per block) |
| Severity Bonus Multiplier | 20 |

### Severity Levels

| Level | Value | Description |
|-------|-------|-------------|
| LOW | 1 | Minor incidents |
| MEDIUM | 2 | Moderate incidents |
| HIGH | 3 | Significant incidents |
| CRITICAL | 4 | Critical incidents |
| EMERGENCY | 5 | Maximum severity |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_UNAUTHORIZED | Caller lacks permission |
| u101 | ERR_TEAM_NOT_FOUND | Team does not exist |
| u102 | ERR_TEAM_ALREADY_EXISTS | Leader already has a team |
| u103 | ERR_INCIDENT_NOT_FOUND | Incident does not exist |
| u104 | ERR_INCIDENT_ALREADY_RESOLVED | Cannot modify resolved incident |
| u105 | ERR_INVALID_TEAM_ID | Invalid team identifier |
| u106 | ERR_INVALID_SEVERITY | Severity not in range 1-5 |
| u107 | ERR_TEAM_NOT_ASSIGNED | No team assigned to incident |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/docs/stacks-cli) (optional, for mainnet deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/TeamFix.git
cd TeamFix
```

2. Install dependencies and verify setup:
```bash
cd TeamFix_contract
clarinet check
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

### Register a Team

```clarity
(contract-call? .TeamFix register-team "Alpha Response Unit")
;; Returns: (ok u1) - team-id
```

### Report an Incident

```clarity
(contract-call? .TeamFix report-incident "Building fire at 123 Main St" u4)
;; Returns: (ok u1) - incident-id
;; Severity u4 = CRITICAL
```

### Assign Incident to Team (Owner Only)

```clarity
(contract-call? .TeamFix assign-incident u1 u1)
;; Assigns incident #1 to team #1
;; Returns: (ok true)
```

### Resolve an Incident (Team Leader Only)

```clarity
(contract-call? .TeamFix resolve-incident u1 "Fire extinguished, no casualties")
;; Returns: (ok { score: u580, response-time: u2 })
```

### Query Team Information

```clarity
(contract-call? .TeamFix get-team u1)
;; Returns team details including effectiveness score

(contract-call? .TeamFix get-team-score u1)
;; Returns: (some u580)

(contract-call? .TeamFix get-team-avg-response-time u1)
;; Returns: (some u2)

(contract-call? .TeamFix get-team-resolution-rate u1)
;; Returns: (some u100) - 100% resolution rate
```

### Query Incident Information

```clarity
(contract-call? .TeamFix get-incident u1)
;; Returns full incident details

(contract-call? .TeamFix get-team-incident-performance u1 u1)
;; Returns: { response-time: u2, score-earned: u580, severity: u4 }
```

### Calculate Hypothetical Score

```clarity
(contract-call? .TeamFix calculate-hypothetical-score u5 u3)
;; Returns: (some u510) - score for 5-block response on severity 3
```

## Contract Functions

### Public Functions

| Function | Parameters | Description | Access |
|----------|------------|-------------|--------|
| `register-team` | `name: string-ascii(64)` | Register a new emergency response team | Anyone |
| `report-incident` | `description: string-ascii(256), severity: uint` | Report a new incident | Anyone |
| `assign-incident` | `incident-id: uint, team-id: uint` | Assign incident to a team | Owner only |
| `resolve-incident` | `incident-id: uint, resolution-notes: string-ascii(256)` | Mark incident as resolved | Team leader only |
| `deactivate-team` | `team-id: uint` | Deactivate a team | Owner only |
| `reactivate-team` | `team-id: uint` | Reactivate a team | Owner only |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-team` | `team-id: uint` | Team details or none |
| `get-team-by-leader` | `leader: principal` | Team details or none |
| `get-team-score` | `team-id: uint` | Effectiveness score or none |
| `get-incident` | `incident-id: uint` | Incident details or none |
| `get-team-incident-performance` | `team-id: uint, incident-id: uint` | Performance record or none |
| `get-team-avg-response-time` | `team-id: uint` | Average response time or none |
| `get-total-teams` | - | Total registered teams |
| `get-total-incidents` | - | Total reported incidents |
| `get-total-resolved-incidents` | - | Total resolved incidents |
| `is-team-active` | `team-id: uint` | Boolean active status |
| `get-team-resolution-rate` | `team-id: uint` | Resolution percentage or none |
| `calculate-hypothetical-score` | `response-time: uint, severity: uint` | Calculated score or none |

## Scoring Algorithm

The effectiveness score is calculated using the following formula:

```
severity_bonus = severity * 20
raw_score = 500 + severity_bonus
time_penalty = response_time * 10
final_score = max(0, raw_score - time_penalty)
```

Where:
- `response_time` is measured in Stacks blocks (approximately 10 minutes per block)
- `severity` ranges from 1 (LOW) to 5 (EMERGENCY)
- Maximum possible score is capped at 1000

### Score Examples

| Severity | Response Time (blocks) | Score |
|----------|----------------------|-------|
| LOW (1) | 2 | 500 |
| MEDIUM (2) | 5 | 490 |
| HIGH (3) | 10 | 460 |
| CRITICAL (4) | 3 | 550 |
| EMERGENCY (5) | 1 | 590 |

## Deployment Guide

### Testnet Deployment

1. Configure Clarinet for testnet in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Ensure you have STX tokens for deployment fees

2. Update deployment configuration for mainnet

3. Deploy using Stacks CLI:
```bash
stx deploy_contract TeamFix_contract/contracts/TeamFix.clar TeamFix <fee> <nonce> <privateKey>
```

### Post-Deployment

After deployment, the deploying address becomes the `CONTRACT_OWNER` with administrative privileges:
- Assigning incidents to teams
- Activating/deactivating teams

## Data Structures

### Team Record

```clarity
{
    name: string-ascii(64),
    leader: principal,
    registered-at: uint,
    is-active: bool,
    total-incidents: uint,
    resolved-incidents: uint,
    effectiveness-score: uint,
    total-response-time: uint
}
```

### Incident Record

```clarity
{
    description: string-ascii(256),
    severity: uint,
    reported-by: principal,
    reported-at: uint,
    assigned-team: (optional uint),
    assigned-at: (optional uint),
    resolved-at: (optional uint),
    is-resolved: bool,
    resolution-notes: string-ascii(256)
}
```

## Security Notes

1. **Owner Privileges**: The contract owner (deployer) has exclusive rights to assign incidents and manage team status. Ensure the deploying wallet is secured appropriately.

2. **Immutable Records**: Once incidents are resolved, they cannot be modified. Resolution data is permanently recorded on-chain.

3. **Single Team per Leader**: Each principal can only lead one team, preventing Sybil attacks on the scoring system.

4. **Input Validation**: Severity levels are validated to be within the 1-5 range. Descriptions are limited to 256 ASCII characters.

5. **No Token Transfers**: This contract does not handle any token transfers, reducing financial risk surface.

6. **Block Height Dependency**: Response times are measured in block heights. Network congestion affecting block times may impact scoring accuracy.

7. **No Upgrade Mechanism**: The contract has no built-in upgrade functionality. Deploy a new version and migrate data manually if changes are needed.

## Project Structure

```
TeamFix/
├── README.md
├── .gitignore
└── TeamFix_contract/
    └── contracts/
        └── TeamFix.clar
```

## License

This project is open source. See LICENSE file for details.

## Contributing

Contributions are welcome. Please submit issues and pull requests to the project repository.
