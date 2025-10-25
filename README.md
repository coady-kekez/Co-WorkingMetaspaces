# Co-WorkingMetaspaces

A decentralized smart contract platform for renting digital office environments on the Stacks blockchain. Co-WorkingMetaspaces enables remote teams to rent virtual office spaces with integrated collaboration tools, managed entirely through blockchain technology.

## Overview

Co-WorkingMetaspaces provides a trustless marketplace where space owners can list virtual office environments and teams can rent them using STX tokens. The contract handles subscriptions, team member access control, and rental management with transparent, on-chain pricing and availability.

## Features

### For Space Owners
- Create and list virtual office spaces with custom pricing
- Set capacity limits and collaboration tool specifications
- Receive automatic payments in STX tokens
- Toggle space availability on-demand
- Update pricing for future rentals
- Track current and historical rentals

### For Renters
- Browse and rent available office spaces
- Specify rental duration in blocks
- Add team members (up to capacity limit)
- Extend active rentals
- Terminate rentals early
- Manage team member access during rental period
- View rental history and access details

### Platform Features
- Block-based pricing model (price-per-block)
- Automatic rental expiration based on block height
- Team access control and member management
- Rental status tracking (active/inactive)
- Conflict prevention for overlapping rentals
- Support for up to 10 collaboration tools per space
- Teams of up to 20 members per rental

## Technical Specifications

### Blockchain
- **Network**: Stacks Blockchain
- **Language**: Clarity
- **Version**: 1.0.0

### Contract Details
- **Name**: Co-WorkingMetaspaces
- **Type**: Smart Contract (Clarity)
- **Standards**: Stacks SIP-009 compatible patterns

### Data Structures

#### Office Spaces
```clarity
{
  space-id: uint,
  name: string-ascii 50,
  description: string-ascii 200,
  owner: principal,
  price-per-block: uint,
  capacity: uint,
  available: bool,
  collaboration-tools: list of 10 string-ascii 30
}
```

#### Rentals
```clarity
{
  rental-id: uint,
  space-id: uint,
  renter: principal,
  team-members: list of 20 principals,
  start-block: uint,
  end-block: uint,
  total-paid: uint,
  active: bool
}
```

### Error Codes
- `u100` - Owner only operation
- `u101` - Resource not found
- `u102` - Resource already exists
- `u103` - Unauthorized access
- `u104` - Insufficient payment
- `u105` - Space unavailable
- `u106` - Invalid duration
- `u107` - Rental expired

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v2.0.0 or higher
- [Node.js](https://nodejs.org/) v18.0.0 or higher
- [Stacks Wallet](https://www.hiro.so/wallet) for blockchain interaction

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd Co-WorkingMetaspaces
```

2. Install dependencies:
```bash
cd Co-WorkingMetaspaces_contract
npm install
```

3. Run tests:
```bash
npm test
```

4. Run tests with coverage:
```bash
npm run test:report
```

5. Watch mode for development:
```bash
npm run test:watch
```

## Usage Examples

### Creating an Office Space

```clarity
;; Create a new office space with collaboration tools
(contract-call? .Co-WorkingMetaspaces create-office-space
  "Remote Team HQ"
  "Modern virtual office with video conferencing and project management tools"
  u100  ;; 100 micro-STX per block
  u10   ;; Capacity of 10 team members
  (list "Zoom" "Slack" "Trello" "GitHub" "Figma")
)
;; Returns: (ok u1) - space ID
```

### Renting an Office Space

```clarity
;; Rent space #1 for 1000 blocks with 3 team members
(contract-call? .Co-WorkingMetaspaces rent-office-space
  u1    ;; space-id
  u1000 ;; duration in blocks (~1 week)
  (list 'ST1J4G6RR643BCG8G8SR6M2D9Z9KXT2NJDRK3FBTK
        'ST20ATRN26N9P05V2F1RHFRV24X8C8M3W54E427B2
        'ST21HMSJATHZ888PD0S0SSTWP4J61TCRJYEVQ0STB)
)
;; Returns: (ok u1) - rental ID
;; Transfers: 100,000 micro-STX to space owner
```

### Extending a Rental

```clarity
;; Extend rental #1 by 500 blocks
(contract-call? .Co-WorkingMetaspaces extend-rental
  u1    ;; rental-id
  u500  ;; additional blocks
)
;; Returns: (ok true)
;; Transfers: 50,000 micro-STX to space owner
```

### Adding Team Members

```clarity
;; Add a new team member to rental #1
(contract-call? .Co-WorkingMetaspaces add-team-member
  u1  ;; rental-id
  'ST3NBRSFKX28FQ2ZJ1MAKX58HKHSDGNV5N7R21XCP
)
;; Returns: (ok true)
```

### Checking Access

```clarity
;; Check if a user has access to rental #1
(contract-call? .Co-WorkingMetaspaces check-access
  u1  ;; rental-id
  'ST1J4G6RR643BCG8G8SR6M2D9Z9KXT2NJDRK3FBTK
)
;; Returns: (ok true) if user is renter or team member
```

### Viewing Space Details

```clarity
;; Get details of space #1
(contract-call? .Co-WorkingMetaspaces get-office-space u1)
;; Returns: (ok (some {...space-details...}))
```

## Contract Functions Documentation

### Public Functions

#### create-office-space
Creates a new virtual office space listing.

**Parameters:**
- `name` (string-ascii 50) - Name of the office space
- `description` (string-ascii 200) - Description of the space
- `price-per-block` (uint) - Rental cost per block in micro-STX
- `capacity` (uint) - Maximum number of team members
- `collaboration-tools` (list 10 string-ascii 30) - List of available tools

**Returns:** `(ok uint)` - New space ID

**Requirements:**
- Price must be greater than 0
- Capacity must be greater than 0

#### rent-office-space
Rents an office space for a specified duration.

**Parameters:**
- `space-id` (uint) - ID of the space to rent
- `duration-blocks` (uint) - Number of blocks to rent
- `team-members` (list 20 principal) - List of team member addresses

**Returns:** `(ok uint)` - New rental ID

**Requirements:**
- Space must exist and be available
- Duration must be greater than 0
- Team size must not exceed space capacity
- Sufficient STX balance for total cost
- No active overlapping rental

**Payment:** Transfers `price-per-block * duration-blocks` STX to space owner

#### extend-rental
Extends an active rental by additional blocks.

**Parameters:**
- `rental-id` (uint) - ID of the rental to extend
- `additional-blocks` (uint) - Number of blocks to add

**Returns:** `(ok true)`

**Requirements:**
- Caller must be the original renter
- Rental must be active
- Additional blocks must be greater than 0
- Sufficient STX balance for additional cost

**Payment:** Transfers `price-per-block * additional-blocks` STX to space owner

#### end-rental
Terminates an active rental early.

**Parameters:**
- `rental-id` (uint) - ID of the rental to end

**Returns:** `(ok true)`

**Requirements:**
- Caller must be the original renter
- Rental must be active

**Note:** No refund is provided for unused blocks

#### add-team-member
Adds a new member to an active rental.

**Parameters:**
- `rental-id` (uint) - ID of the rental
- `new-member` (principal) - Address of the new team member

**Returns:** `(ok true)`

**Requirements:**
- Caller must be the original renter
- Rental must be active and not expired
- Current team size must be below capacity
- Current block must be before rental end block

#### toggle-space-availability
Toggles the availability status of an office space.

**Parameters:**
- `space-id` (uint) - ID of the space

**Returns:** `(ok true)`

**Requirements:**
- Caller must be the space owner

#### update-space-price
Updates the price per block for an office space.

**Parameters:**
- `space-id` (uint) - ID of the space
- `new-price` (uint) - New price per block in micro-STX

**Returns:** `(ok true)`

**Requirements:**
- Caller must be the space owner
- New price must be greater than 0

**Note:** Only affects future rentals, not active ones

### Read-Only Functions

#### get-office-space
Retrieves office space details.

**Parameters:**
- `space-id` (uint) - ID of the space

**Returns:** `(ok (optional {...}))` - Space details or none

#### get-rental
Retrieves rental details.

**Parameters:**
- `rental-id` (uint) - ID of the rental

**Returns:** `(ok (optional {...}))` - Rental details or none

#### check-access
Checks if a user has access to a rental.

**Parameters:**
- `rental-id` (uint) - ID of the rental
- `user` (principal) - User address to check

**Returns:** `(ok bool)` - True if user is renter or team member

#### is-rental-active
Checks if a rental is currently active and not expired.

**Parameters:**
- `rental-id` (uint) - ID of the rental

**Returns:** `(ok bool)` - True if active and current block < end block

#### get-user-rentals
Retrieves all rental IDs for a user.

**Parameters:**
- `user` (principal) - User address

**Returns:** `(ok (optional {rental-ids: ...}))` - List of rental IDs

#### get-space-current-rental
Gets the current active rental for a space.

**Parameters:**
- `space-id` (uint) - ID of the space

**Returns:** `(ok (optional {current-rental-id: ...}))` - Current rental ID or none

#### get-total-spaces
Returns the total number of spaces created.

**Returns:** `(ok uint)` - Total space count

#### get-total-rentals
Returns the total number of rentals created.

**Returns:** `(ok uint)` - Total rental count

## Deployment Guide

### Local Deployment (Testnet)

1. Configure Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .Co-WorkingMetaspaces get-total-spaces)
```

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Configure mainnet settings:
```bash
clarinet deployments generate --mainnet
```

3. Review deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

5. Verify contract deployment on [Stacks Explorer](https://explorer.stacks.co/)

### Post-Deployment

1. Note the deployed contract address
2. Update frontend/client configurations
3. Monitor initial transactions
4. Set up event indexing if needed

## Security Notes

### Access Control
- All space management functions verify ownership through `tx-sender`
- Team member access is explicitly granted and tracked
- Rental modifications restricted to original renter
- No administrative backdoors or privileged functions

### Payment Security
- All payments use atomic `stx-transfer?` operations
- Funds transfer before state updates (checks-effects-interactions pattern)
- No refund mechanism prevents reentrancy concerns
- Price validation prevents zero-cost rentals

### State Management
- Rental conflicts prevented through active rental checking
- Block height used for time-based expiration
- Capacity limits enforced before accepting rentals
- List size constraints prevent denial-of-service attacks

### Known Limitations
- No partial refunds for early termination
- Price changes don't affect active rentals
- Maximum 20 team members per rental
- Maximum 50 rentals tracked per user
- Maximum 10 collaboration tools per space

### Best Practices
1. Always verify space availability before renting
2. Check current block height to estimate rental duration
3. Verify team member count against capacity
4. Confirm sufficient STX balance before transactions
5. Monitor rental expiration to extend if needed
6. Test all operations on testnet before mainnet deployment

### Audit Recommendations
- Review all public functions for authorization checks
- Verify arithmetic operations for overflow/underflow
- Test edge cases for list operations
- Validate block height comparisons
- Assess gas costs for common operations
- Consider formal verification for critical functions

## Development

### Testing
The project includes comprehensive test coverage using Vitest and Clarinet SDK.

Run tests:
```bash
npm test
```

Generate coverage report:
```bash
npm run test:report
```

### Project Structure
```
Co-WorkingMetaspaces/
├── Co-WorkingMetaspaces_contract/
│   ├── contracts/
│   │   └── Co-WorkingMetaspaces.clar
│   ├── tests/
│   ├── package.json
│   └── tsconfig.json
└── README.md
```

## License

ISC

## Contributing

Contributions are welcome. Please ensure all tests pass and add new tests for additional functionality.

## Support

For issues, questions, or contributions, please open an issue in the project repository.

---

Built with Clarity on Stacks Blockchain
