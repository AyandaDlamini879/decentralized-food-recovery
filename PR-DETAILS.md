## Overview

This PR introduces the food redistribution hub smart contract that enables transparent and efficient coordination between food donors and recipient organizations to reduce food waste and combat hunger.

## Changes

### Smart Contract: food-redistribution-hub

A comprehensive Clarity smart contract (369 lines) that manages the complete food redistribution lifecycle:

**Core Features:**
- Organization registration and management for donors, recipients, and dual-role entities
- Food item listing with quality grading, expiration tracking, and allergen information
- Distribution request and coordination workflow
- Multi-stage distribution status tracking (requested → matched → in-transit → completed)
- Safety protocol compliance verification including temperature and handling checks
- Impact measurement tracking meals served, people helped, and waste prevented

**Key Functions:**
- `register-organization`: Onboard food donors and recipient organizations
- `list-food-item`: Donors can list surplus food with detailed metadata
- `request-distribution`: Recipients request specific food items
- `approve-distribution`: Donors approve and match distribution requests
- `mark-in-transit`: Track food items during transport with temperature verification
- `complete-distribution`: Finalize distributions and record impact metrics
- `record-safety-check`: Document food safety compliance throughout the process
- `cancel-distribution`: Allow either party to cancel before completion

**Data Structures:**
- Organizations map with type classification, capacity, and activity tracking
- Food items registry with quality grades, expiration dates, and availability status
- Distribution records with complete status lifecycle
- Safety records for compliance verification
- Impact metrics per organization for measuring community outcomes

**Impact Tracking:**
- Total meals served across all distributions
- Weight of food redistributed (waste prevented)
- People helped estimates based on meal counts
- Per-organization distribution completion metrics

## Testing

Contract passes `clarinet check` with valid syntax (12 warnings related to unchecked data are expected for input parameters).

## Benefits

- Reduces food waste by creating efficient redistribution channels
- Provides transparent tracking of food from donor to recipient
- Ensures food safety through protocol verification
- Measures real-world impact on hunger relief
- Creates accountability for all participants
- Enables data-driven decision making for food security programs
