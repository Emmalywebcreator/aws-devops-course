# aws-devops-platform: Phase 2 summary

<!-- Module 2.9, Lab 6. One page, for someone who has never seen this repo: an interviewer, or a new teammate.
     Every section below is required (the gate's summary checklist). Delete these comments when done. -->

## What it is

<!-- Two or three sentences: what the service does, where it runs, who looks after it. -->

## Architecture

<!-- A diagram, in text or as an image (docs/architecture.png). It must show:
     the request path: user → load balancer (:80, and :8080 for testing) → target groups → ECS task in a public subnet;
     the release path: pull request → CI → merge → image in ECR → Terraform apply → blue/green → approval → users. -->

```text

```

## How a release reaches users

<!-- Five to eight short steps. Where a person decides, and how a bad release rolls back by itself. -->

## How we know it's healthy

<!-- The two SLOs, the alarms and who they email, the dashboard, the runbook. -->

## What it costs

<!-- From docs/cost.md: per day while dev is up, per month while it's down. -->

## Rebuild and tear down

<!-- One sentence each, and a link to the README section. How long a rebuild took you. -->

## What it deliberately doesn't do yet

<!-- At least three things, each with one line on why not yet (for example: one environment only; no HTTPS;
     no private subnets). Say what you'd need before doing it, not which course module covers it. -->

## Decisions

<!-- Link the five ADRs in docs/adr/, one line each. -->
