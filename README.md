
A blockchain-based platform enabling communities to directly support agricultural producers through tokenized crowdfunding campaigns. Contributors receive proportional shares of harvest proceeds based on their backing amount.

## Overview

This system connects supporters with farmers seeking capital for seasonal inputs like seeds, fertilizer, equipment, and labor. Each campaign represents a specific growing season with defined funding goals, timelines, and expected returns. Once a campaign reaches its target, funds are released to the farmer. After harvest, the farmer distributes yields back to all contributors proportionally.

## Core Mechanics

**Campaign Creation**
- Farmers establish campaigns with funding targets, duration, and yield distribution percentages
- Each campaign has distinct phases: funding, active, completed, or cancelled
- Minimum contribution amounts prevent fragmentation
- Campaigns must reach full funding within deadline or funds are returned

**Community Backing**
- Supporters contribute STX tokens to campaigns they believe in
- Contributions are tracked per-backer and locked until campaign outcome
- Backers receive proportional claim tickets representing their share
- Refunds available if campaign fails to meet goal

**Yield Distribution**
- Farmers deposit harvest proceeds after successful growing seasons
- Distribution pool is allocated based on each backer's percentage of total funding
- Backers claim their proportional returns at any time after yield deposit
- Unclaimed yields remain available indefinitely

**Safety Features**
- Campaigns can only advance forward through defined phases
- Funds cannot be withdrawn during active growing periods
- All distributions are mathematically verified for accuracy
- Emergency cancellation available before funding completes

## Technical Architecture

Built entirely in Clarity smart contract language for Stacks blockchain. Uses native STX token for all transactions. State management through maps tracking campaigns, contributions, and claims. Integer arithmetic with safety checks prevents overflow and rounding errors.

## Contract Functions

### Public Functions
- `create-campaign` - Farmer establishes new funding campaign
- `back-campaign` - Community member contributes to campaign
- `finalize-campaign` - Locks campaign once funding goal reached
- `deposit-yield` - Farmer adds harvest proceeds for distribution
- `claim-yield` - Backer withdraws their proportional share
- `cancel-campaign` - Abort campaign before finalization
- `refund-contribution` - Recover funds from failed campaign

### Read-Only Functions
- `get-campaign` - Retrieve full campaign details
- `get-contribution` - View specific backer's contribution
- `get-claimable-yield` - Calculate available returns for backer
- `calculate-yield-share` - Compute proportional distribution amount

## Use Cases

**Smallholder Farmers**: Access capital without traditional lending requirements or high interest rates

**Local Communities**: Support regional agriculture and receive direct economic returns from harvests

**Sustainable Agriculture**: Fund organic or regenerative farming practices with aligned value supporters

**Seasonal Operations**: Match funding cycles to natural growing seasons with clear timeline expectations

## Security Considerations

All fund transfers use native STX transfers with built-in blockchain security. Campaign state transitions are unidirectional preventing manipulation. Mathematical operations use Clarity's overflow-safe integer types. No external dependencies or cross-contract calls minimize attack surface.

## Development

Built with Clarinet development tools. Run syntax validation with `clarinet check`. All state changes emit clear error codes for debugging.
