# What this platform costs

<!-- Module 2.9, Lab 5. Copy to docs/cost.md and fill it in from YOUR Cost Explorer output (gate checks K3, K4,
     plus Lab 5 steps 2 and 3). Real numbers, in USD, with the dates they cover. Delete these comments when done. -->

- **Period covered:** <FROM> to <the day before you ran the queries>
- **Cost allocation tags active since:** <Lab 1 date>; backfilled from <FROM>
- **Queried on:** <date> (Cost Explorer data can lag by up to 24 hours; the current month is an estimate)

## Phase 2, by `phase` tag (K3)

| Group | What it is | USD |
|---|---|---|
| `phase$2` | dev, every time it was up (and 2.1's by-hand service) | |
| `phase$1` | bootstrap: ECR images, the state bucket | |
| `phase$` (untagged) | see below | |
| **Total** | | |

## Dev, by service (K4)

| Service | USD | Why it costs this (which resource, billed how) |
|---|---|---|
| | | |
| **Total** | | |

## What's untagged, and why

<!-- From Lab 5 step 2. For each service in the untagged group: is there a resource you could tag, or is it a cost
     with no resource behind it? -->

## The rebuild day: estimate vs real

| | USD |
|---|---|
| Estimate: hours up × USD 0.050, plus dashboard and alarms | |
| Real (Lab 5 step 3) | |
| Difference, and the likely reason | |

## The numbers a teammate will ask for

- **Dev, per day while it's up:** USD
- **The account, per month while dev is down:** USD (what keeps billing: …)
- **The cost trap to watch for:** <one sentence: what would make this bill jump, and how you'd notice>
