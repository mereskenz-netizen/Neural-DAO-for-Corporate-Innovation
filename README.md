# Neural DAO for Corporate Innovation 🧠🏢

On-chain governance for corporate innovation portfolios, powered by a Neural DAO that curates, votes, and executes innovation proposals.

## Contract overview 🔍

The core contract is `neural-dao-corporate-innovation.clar` and provides:

- Membership-managed DAO for corporate innovation
- Proposal submission with titles and rich descriptions
- Time-bound voting windows using `stacks-block-height`
- Simple 3-way voting (for, against, abstain)
- Quorum and approval thresholds in basis points
- Execution flag once proposals are approved

## Data model 🧱

### Global vars

- `dao-owner: principal` – administrator of DAO parameters and membership
- `proposal-count: uint` – incremental proposal ID counter
- `voting-period: uint` – number of blocks proposals stay open
- `quorum-bips: uint` – quorum threshold in basis points (0–10000)
- `approval-bips: uint` – approval threshold in basis points (0–10000)

### Maps

- `members`:
  - key: `{ account: principal }`
  - value: `{ active: bool }`
- `proposals`:
  - key: `{ id: uint }`
  - value: `{ proposer, title, description, created-at-height, created-at-time, start-height, end-height, for-votes, against-votes, abstain-votes, executed }`
- `votes`:
  - key: `{ id: uint, voter: principal }`
  - value: `{ choice: uint, weight: uint }`

## Lifecycle of an innovation proposal 🚀

1. DAO owner adds corporate participants as members.
2. A member submits a proposal with a title and description.
3. Voting opens immediately and runs for `voting-period` blocks.
4. Members cast votes: `for`, `against`, or `abstain`.
5. After the end height, anyone can call `execute-proposal`.
6. If quorum and approval thresholds are met, the proposal is marked `executed: true` on-chain.

## Key functions 🧩

### Admin

- `set-dao-owner (new-owner)`
- `set-voting-params (new-voting-period new-quorum-bips new-approval-bips)`
- `add-member (account)`
- `remove-member (account)`

### Proposals

- `submit-proposal (title description)` → returns `proposal-id`
- `get-proposal (proposal-id)` → full proposal tuple
- `get-proposal-count()`
- `is-executed (proposal-id)`

### Voting

- `cast-vote (proposal-id choice)` where `choice` is:
  - `u1` = for
  - `u2` = against
  - `u3` = abstain
- `get-vote (proposal-id voter)`
- `get-vote-choice (proposal-id voter)`
- `get-vote-weight (proposal-id voter)`
- `get-tallies (proposal-id)`
- `get-quorum-reached (proposal-id)`
- `get-approved (proposal-id)`
- `execute-proposal (proposal-id)`

### Utility

- `is-member (account)`
- `get-dao-owner()`
- `get-voting-params()`
- `get-proposal-count()`
- `get-current-height()` – returns `stacks-block-height`
- `get-current-time()` – uses `get-stacks-block-info?` for block time
- `get-config()` – summary view of DAO configuration

## Running checks ✅

From the project root:

```bash path=null start=null
clarinet check
```

This will type-check and analyze the `neural-dao-corporate-innovation` contract.

## Using Clarinet console 🧪

Start the console:

```bash path=null start=null
clarinet console
```

Example session:

```clarity path=null start=null
(contract-call? .neural-dao-corporate-innovation add-member 'SP2C2...CORP1)
(contract-call? .neural-dao-corporate-innovation add-member 'SP2C2...CORP2)

(define-constant title "AI R&D Lab")
(define-constant desc u"Create a dedicated AI research lab for internal innovation.")

(contract-call? .neural-dao-corporate-innovation submit-proposal title desc)

(define-constant proposal-id u1)

(contract-call? .neural-dao-corporate-innovation cast-vote proposal-id u1)

(contract-call? .neural-dao-corporate-innovation get-tallies proposal-id)
```

## Deployment 🌐

1. Build and test locally with Clarinet.
2. Deploy the contract to your target Stacks network.
3. Connect your corporate innovation dashboard or governance UI to this contract for end-to-end proposal and voting flows.
