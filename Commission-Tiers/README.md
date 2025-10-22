# Multi-Level Referral Rewards System

A comprehensive smart contract implementation for managing hierarchical referral networks with tiered reward distributions on the Stacks blockchain.

## Overview

This smart contract implements a five-tier referral rewards system that enables users to earn rewards through a hierarchical network structure. The system tracks referral relationships, distributes rewards proportionally across multiple tiers, and provides administrative controls for platform management.

## Features

### Core Functionality

- Five-tier deep referral network support
- Customizable reward percentages per tier
- Unique referral code generation and management
- Circular referral detection and prevention
- Self-referral blocking mechanisms
- Transaction-based reward distribution
- Real-time reward tracking and accumulation

### Administrative Controls

- Multi-administrator support with role-based permissions
- Contract suspension capability for emergency situations
- Configurable minimum transaction thresholds
- Tier-specific reward percentage adjustments
- User account status management
- Administrative privilege grant and revocation

### Security Features

- Circular referral pattern detection
- Principal address validation
- Referral code format validation
- Transaction amount validation
- Active status verification
- Authorization checks on all administrative functions

## Technical Specifications

### Constants

**Maximum Limits:**
- Maximum Referral Depth: 5 tiers
- Maximum Referral Code Length: 20 characters
- Minimum Referral Code Length: 3 characters
- Maximum Activity Threshold: 1,000,000,000,000 units
- Minimum Activity Threshold: 1 unit

**Error Codes:**
- u100: Unauthorized Access
- u101: Duplicate Registration
- u102: Unregistered User
- u103: Invalid Referral Code
- u104: Self-Referral Prohibited
- u105: Circular Referral Detected
- u106: Insufficient Balance
- u107: Invalid Transaction Amount
- u108: Referral Code In Use
- u109: Invalid Percentage Value
- u110: Contract Suspended
- u111: Invalid Tier Level
- u112: Invalid Principal Address
- u113: Invalid Threshold Value

### Default Tier Reward Structure

The contract initializes with the following reward percentages (in basis points, where 10000 = 100%):

- Tier 1: 10.00% (1000 basis points)
- Tier 2: 5.00% (500 basis points)
- Tier 3: 3.00% (300 basis points)
- Tier 4: 2.00% (200 basis points)
- Tier 5: 1.00% (100 basis points)

## Data Structures

### Participant Profiles

Stores comprehensive user information including:
- Unique referral identifier (3-20 character string)
- Upstream referrer address (optional)
- Registration block height
- Count of downstream referrals
- Total accumulated rewards
- Account active status

### Referral Identifier Registry

Maps referral codes to participant addresses for quick lookups and validation.

### Tier Reward Percentages

Configurable reward percentages for each tier level, stored in basis points.

### Referral Connection Records

Tracks relationships between referrers and referees with:
- Connection establishment block height
- Total rewards transferred
- Connection active status

### Administrative Permissions

Manages administrator access rights and permission status.

## Public Functions

### User Registration and Management

**register-new-participant**
```clarity
(register-new-participant (referral-identifier (string-ascii 20)) (referrer-code (optional (string-ascii 20))))
```
Registers a new participant with a unique referral code and optional referrer.

**update-referral-identifier**
```clarity
(update-referral-identifier (new-identifier (string-ascii 20)))
```
Allows users to change their referral code.

### Reward Processing

**process-referral-rewards**
```clarity
(process-referral-rewards (participant-address principal) (transaction-value uint))
```
Processes and distributes rewards through the referral network based on transaction value.

### Administrative Functions

**configure-tier-reward-percentage**
```clarity
(configure-tier-reward-percentage (tier-level uint) (percentage-basis-points uint))
```
Configures reward percentages for specific tiers.

**grant-administrative-privileges**
```clarity
(grant-administrative-privileges (new-administrator-address principal))
```
Grants administrative permissions to a new address (owner only).

**revoke-administrative-privileges**
```clarity
(revoke-administrative-privileges (administrator-address principal))
```
Revokes administrative permissions from an address (owner only).

**toggle-contract-suspension-status**
```clarity
(toggle-contract-suspension-status (should-suspend bool))
```
Suspends or resumes contract operations.

**update-minimum-transaction-threshold**
```clarity
(update-minimum-transaction-threshold (new-threshold-value uint))
```
Updates the minimum qualifying transaction amount.

**modify-participant-status**
```clarity
(modify-participant-status (target-participant-address principal) (new-active-status bool))
```
Activates or deactivates a participant account.

## Read-Only Functions

**retrieve-participant-profile**
```clarity
(retrieve-participant-profile (participant-address principal))
```
Returns the complete profile of a participant.

**lookup-participant-by-referral-code**
```clarity
(lookup-participant-by-referral-code (referral-identifier (string-ascii 20)))
```
Looks up a participant address by referral code.

**retrieve-tier-reward-configuration**
```clarity
(retrieve-tier-reward-configuration (tier-level uint))
```
Returns the reward configuration for a specific tier.

**retrieve-referral-connection**
```clarity
(retrieve-referral-connection (upstream-participant principal) (downstream-participant principal))
```
Returns connection details between two participants.

**verify-administrator-status**
```clarity
(verify-administrator-status (participant-address principal))
```
Checks if an address has administrative privileges.

**retrieve-platform-statistics**
```clarity
(retrieve-platform-statistics)
```
Returns comprehensive platform statistics including total users and rewards distributed.

**check-suspension-status**
```clarity
(check-suspension-status)
```
Returns the current contract suspension status.

**trace-upstream-referral-network**
```clarity
(trace-upstream-referral-network (participant-address principal))
```
Returns the complete upstream referral chain (all five tiers) for a participant.