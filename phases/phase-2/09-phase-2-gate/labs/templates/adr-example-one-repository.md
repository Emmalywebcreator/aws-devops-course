# ADR 0000: One repository for the app and its infrastructure

- **Status:** accepted
- **Date:** 2026-11-20

<!-- A worked example for module 2.9. It records a real decision of this course that is NOT one of the five
     you write, so you can see the shape without being handed an answer. Yours should be about this long. -->

## Context

`orders-api` is one small service, built and run by one person. Its code (`app/`), its image (`Dockerfile`), its pipelines (`.github/workflows/`) and its infrastructure (`infra/`) change together: adding `/version` in 1.1 needed a Dockerfile change in 1.6 and, later, a task definition that passes `APP_VERSION`. The Deploy workflow builds the image from a commit and applies Terraform from the same commit, so "which infrastructure goes with which code?" must have one answer.

## Options considered

1. **One repository** for app, pipelines and infrastructure. One pull request can change all three; one commit identifies the whole system.
2. **Two repositories**, app and infrastructure. Infrastructure can have its own reviewers and permissions, but a change that needs both becomes two pull requests that must be merged in the right order, and the Deploy workflow has to know which infrastructure commit matches which image.

## Decision

Keep the app, pipelines and infrastructure in the `aws-devops-platform` repository.

## Consequences

- **Good:** one pull request reviews a change end to end; `sha-<commit>` names the code *and* the infrastructure it was deployed with; the clean-room rebuild is one `git clone`.
- **Bad:** everyone who can merge app code can also merge infrastructure changes, so review is the only control (the `gha-deploy` role limits what CI can change, not what a person can merge). CI has to work out which workflows a change affects: `terraform.yml` runs only on infrastructure paths, for that reason.
- **Revisit if:** a second team owns the infrastructure, or several services share it.
