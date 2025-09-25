# VERIFIABLE - AI Content Authentication System

## Overview

**VERIFIABLE** is a decentralized system designed to authenticate digital content, combat deepfakes, and address AI-generated misinformation. It enables creators, journalists, and organizations to register authentic content with cryptographic proofs, while the community can verify, report, and vote on suspicious or fake content.

---

## Features

* Register authentic digital content with cryptographic proof
* Community-driven verification of content authenticity
* Register as a verified reporter with stake and reputation requirements
* Report suspicious or deepfake content with supporting evidence
* Reputation-based voting on reports to determine authenticity
* Rewards for successful reporters and penalties for false claims
* Track user reputation, content authenticity scores, and voting history
* Contract owner emergency withdrawal for critical cases

---

## Data Structures

* **content-registry**: Stores registered content and authenticity details
* **suspicious-reports**: Tracks reports of suspicious or fake content
* **verified-reporters**: Registry of active, staked reporters with reputation scores
* **report-votes**: Records user votes to prevent double voting
* **user-reputation**: Tracks reputation, votes, and accuracy of users

---

## Key Functions

### Content Registration

* `register-content(content-hash, title, description, content-type, stake-amount)` – Register authentic content
* `verify-content(content-hash)` – Community verification of registered content

### Reporter Management

* `register-reporter(stake-amount)` – Register as a verified reporter with stake and reputation

### Reporting & Voting

* `report-suspicious-content(content-hash, report-type, evidence-hash, stake-amount)` – File a suspicious content report
* `vote-on-report(report-id, vote)` – Vote on reports (authentic or fake)
* `resolve-report(report-id)` – Resolve a report after voting ends

### Rewards

* `claim-reporter-reward(report-id)` – Claim staking rewards for successful reports

### Read-Only

* `get-content-info(content-hash)` – Retrieve content details
* `get-report-info(report-id)` – Retrieve report details
* `get-reporter-info(reporter)` – Retrieve reporter stats
* `get-user-reputation(user)` – Get user reputation
* `get-contract-stats()` – View contract statistics
* `is-content-verified(content-hash)` – Check content authenticity status
* `get-authenticity-score(content-hash)` – Get content authenticity score
* `get-voting-status(report-id)` – Get voting progress and resolution

### Admin

* `emergency-withdraw(amount)` – Contract owner emergency withdrawal

---

## Variables

* **next-report-id** – Incremental ID for reports
* **total-content-registered** – Total authentic content registered
* **total-reports-filed** – Total reports submitted
* **contract-balance** – Tracks total stake held in the contract

---

## Error Codes

* `ERR-NOT-AUTHORIZED (100)` – Unauthorized action
* `ERR-INVALID-CONTENT (101)` – Invalid content hash or data
* `ERR-CONTENT-EXISTS (102)` – Content already registered
* `ERR-CONTENT-NOT-FOUND (103)` – Content not found
* `ERR-INSUFFICIENT-STAKE (104)` – Not enough stake provided
* `ERR-VOTING-ENDED (105)` – Voting already ended
* `ERR-VOTING-ACTIVE (106)` – Voting still active
* `ERR-ALREADY-VOTED (107)` – Duplicate voting attempt
* `ERR-INVALID-REPORTER (108)` – Invalid or inactive reporter
* `ERR-REPORTER-EXISTS (109)` – Reporter already registered
* `ERR-INVALID-VERIFICATION-TYPE (110)` – Invalid verification type
* `ERR-INSUFFICIENT-REPUTATION (111)` – Not enough reputation
* `ERR-CLAIM-TOO-EARLY (112)` – Claim attempted before waiting period
