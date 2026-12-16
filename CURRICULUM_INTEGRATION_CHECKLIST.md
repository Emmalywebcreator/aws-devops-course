# Curriculum Integration Checklist

**Project:** AWS DevOps Engineering Course
**Purpose:** Integrate all Phase 1 and Phase 2 learning modules from the original 28-week curriculum into the expanded course website before beginning the learning journey. (Phase 0 and Phase 3 are tracked in `PROGRESS.md`.)

**Status legend**
- [ ] Missing / not verified
- [x] Verified complete
- [~] Partially integrated, or integrated but not yet verified the way the item asks (the note says what's missing)
- [>] Intentionally relocated (document the destination)

> Do not mark a module complete merely because a link exists. Verify its content, exercises, assessment, navigation and accessibility.

**Reconciled 2026-12-16** from the repo and a local build. "Verified" here means checked in the repo or the local build by an agent. Nothing has yet been run end to end by a human against AWS (`PROGRESS.md` fix list #25). Items that need a browser, the deployed site, or a human run stay open or partial.

---

## 0. Integration rules

- [x] Keep the expanded repository as the primary course platform: the Eleventy site builds from `/phases`, `/assessments`, `/solutions`.
- [x] Preserve the original 28-week curriculum as a reference: archived at `/legacy/`, with a banner and `noindex`.
- [x] Avoid silently deleting or shortening original learning objectives, labs, code or assessments: every legacy unit has a destination or a recorded cut in `MAPPING.md`.
- [x] Document intentional changes or relocations: `MAPPING.md` (decisions M-1…M-8, B-1…B-3), the "Moved to Phase 3" table in `PROGRESS.md`.
- [ ] Verify each module locally in the browser and on the deployed website: the local build passes; no browser or deployed-site review yet.
- [~] Confirm that progress tracking, navigation and assessment gates behave correctly: gates and progress exist (see sections 5–6); not tested in a browser.

## 1. Source inventory

- [x] Review the original 28-week course and list all modules, lessons, labs, exercises, projects and gate requirements: `AUDIT.md`, `MAPPING.md`.
- [x] Review the expanded repository's module directories and navigation: 28 modules, all listed on the home page.
- [x] Review the existing `MAPPING.md` migration plan: every Phase 1–2 row is built (`PROGRESS.md` module table).
- [x] Review the current Phase 0 content to avoid duplication: Phase 2 modules link back to Phase 0 instead of repeating it (e.g. 2.1 reuses 0.5's VPC scripts).
- [x] Review Phase 3 content and its dependencies: `phases/phase-2/CONTRACT.md` reconciled (session 22), Phase 3 fixed against it (session 23).
- [x] Identify every source item that has no destination: none left; cuts are recorded with reasons in `MAPPING.md`.
- [x] Identify new-platform content not present in the original: listed in `MAPPING.md` as "new" (Phase 0, the gates, 2.9, 3.6, failure drills).

## 2. Phase 1 — CI/CD and AWS application deployment

For each module below, verify that its full lesson content, practical work, assessment, navigation and any required solution/reference are integrated.

- [~] **1.1 — The app: build and test locally** (from M1 W1; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **1.2 — Containers: Dockerfile and Compose** (from M1 W2; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **1.3 — Continuous integration with GitHub Actions** (from M1 W4 (CI); `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **1.4 — Infrastructure as Code intro: Terraform with local state** (from M2 W1 + new; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **1.5 — CI publishes images to ECR via OIDC** (from M1 W3–W4; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **1.6 — Phase 1 gate** (from M1 W6 + new gate; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Gate instructions: `assessments/phase-1-gate.md`
  - [x] Required evidence and rubric: evidence template in the module's `labs/templates/`; rubric in `solutions/assessments/`
  - [x] Failure/remediation guidance: "Routing on failure" in the gate file
  - [x] Reassessment process: fix only the failing part and re-check it; written explanations after 24 hours
  - [~] Gate status correctly controls progression: by design the site has no accounts and doesn't lock modules; the gate is evidence the learner grades (or a mentor does). Unlock = the next phase's prerequisites name this gate

## 3. Phase 2 — Infrastructure as Code and environments

Titles and sequence verified against `MAPPING.md` (the source column names the legacy month and week).

- [~] **2.1 — ECS on Fargate by hand** (from M1 W3; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **2.2 — Terraform for real: remote state, modules, network + ECS** (from M2 W1–W2, W4; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **2.3 — Continuous deployment + rollback basics** (from M1 W4–W5; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **2.4 — Terraform in CI + drift detection** (from M2 W3; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **2.5 — Safe releases I: versioned, immutable artifacts** (from M3 W1–W2; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **2.6 — Safe releases II: blue/green, approval, automatic rollback** (from M3 W3–W4; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **2.7 — Observability I: structured logs, metrics, SLOs** (from M4 W1–W2; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **2.8 — Observability II: alarms, dashboards, incident drill** (from M4 W3–W4; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Learning objectives and explanations: section 1 (Goal) and section 5 (Concepts), voice-reviewed
  - [x] Practical/lab and instructions: section 6, each lab with task, expected result, verification, teardown and cost note; a debugging lab in section 7
  - [x] Assessment or evidence requirements: section 8 self-check, answers in `solutions/self-check.md`; feeds the phase gate
  - [~] Navigation and progress tracking: listed on the home page and with a "Mark module complete" button (local build); previous/next links; not checked in a browser
- [~] **2.9 — Phase 2 gate** (from M2 W4 + M6 W1–W2 + new gate; `MAPPING.md`) · integrated and reviewed (qa/voice/cost); not yet run by a human
  - [x] Gate instructions: `assessments/phase-2-gate.md`
  - [x] Required evidence and rubric: evidence template in the module's `labs/templates/`; rubric in `solutions/assessments/`
  - [x] Failure/remediation guidance: "Routing on failure" in the gate file
  - [x] Reassessment process: fix only the failing part and re-check it; written explanations after 24 hours
  - [~] Gate status correctly controls progression: by design the site has no accounts and doesn't lock modules; the gate is evidence the learner grades (or a mentor does). Unlock = the next phase's prerequisites name this gate

## 4. Content migration audit — every lesson

Applied per module during each module's review (qa, voice, cost; `PROGRESS.md` fix lists).

- [x] The module has the correct title, number and sequence: front-matter `moduleId`/`title` validated by the build (no warnings).
- [x] All original learning objectives are preserved or deliberately revised: `MAPPING.md`.
- [x] Explanations are complete and beginner-accessible: voice reviews.
- [x] Technical terms are explained when first introduced: voice reviews.
- [~] Examples, diagrams, code and commands are migrated and checked: checked against tool help, service models, stubs, moto and `terraform validate`; not yet run by a human.
- [x] Labs include prerequisites, steps, expected outcomes and verification: the required template, section 6.
- [x] Troubleshooting/failure exercises are included: a debugging lab in every module (`hasDebuggingLab: true`, 28/28).
- [x] Exercises or knowledge checks are present: a self-check in every module.
- [x] Assessment criteria and evidence requirements are clear: per-module "Done when"; gate files.
- [x] Solutions or reference material are handled appropriately: under `solutions/`, not linked from the lesson navigation, `noindex`.
- [x] AWS cost, safety and cleanup instructions are included: section 4 and section 9 in every module.
- [x] Links, downloads and code references work: the build checks every relative link (no missing-file warnings).
- [x] Previous/next lesson links work: added 2026-12-16 (`base.njk`, `neighbours` filter), in course order across phases; checked in the local build.
- [x] The module is reachable from the main course navigation: 28/28 on the home page.
- [~] Completion/progress tracking behaves as intended: per-module "Mark complete" saved in the browser; not tested in a browser.

## 5. Assessment and gate integration

- [x] Phase 1 gate is linked to the correct Phase 1 modules: `assessments/phase-1-gate.md` (Gates A–B list 1.1–1.5).
- [x] Phase 2 gate is linked to the correct Phase 2 modules: `assessments/phase-2-gate.md` (2.1–2.8).
- [x] Gate requirements reflect the skills taught in the modules: each explanation's "Maps to" column.
- [x] Gate tasks test independent practical competence, not only recall: real command output (Gate C), clean-room rebuilds, debugging labs.
- [~] Time limits account for environmental delays and accessibility: gates have no time limits; each module's time estimate is a range. No accessibility review yet.
- [x] Evidence submission/verification instructions are clear: evidence templates, the account-ID `sed`, rubrics.
- [x] Failed gates provide actionable remediation: "Routing on failure" in each gate.
- [x] Learners can reassess after remediation: fix only the failing part, then re-check it.
- [~] Passing a gate unlocks the intended next stage: next-phase modules list the gate as a prerequisite; the site doesn't enforce it (no accounts, by design).
- [~] Gate status and learner progress persist correctly: browser storage only; not tested in a browser.
- [x] No gate is accidentally bypassed or blocks the learner without explanation: prerequisites are explicit in every module's front-matter and section 2.

## 6. Website navigation and functionality

- [x] Every Phase 1 module is listed and reachable: 6/6 on the home page (local build).
- [x] Every Phase 2 module is listed and reachable: 9/9.
- [x] Phase and module labels are consistent across the platform: from front-matter only (CLAUDE.md contract), validated by the build.
- [x] Previous/next navigation follows the intended learning order: course order by module ID (0.0 → 3.6), gates included; local build.
- [ ] Breadcrumbs or other navigation aids work, if present: not reviewed in a browser.
- [~] Progress indicators reflect actual completion: they reflect what the learner marks; not tested in a browser.
- [x] Links do not point to missing pages or incorrect paths: build link check, no warnings.
- [x] No placeholder or empty module pages remain unintentionally: every module has all 10 sections (template check in reviews).
- [ ] Mobile layout is usable: not reviewed.
- [~] Browser refresh does not unexpectedly lose saved progress: `localStorage` by design; not tested.
- [ ] A new learner can navigate the course without assistance: needs a real learner.

## 7. Technical verification

- [x] Run the project's documented build command successfully: `npm run build` (2026-12-16).
- [x] Resolve build errors and warnings that affect functionality: the only warnings are `lastVerified: null` (28, needs human runs) and no `SITE_URL` locally (set on Vercel).
- [ ] Check console errors and failed requests: needs a browser.
- [x] Check internal links and routes: build link check.
- [~] Check code blocks, diagrams, images and downloadable resources: code blocks reviewed; not viewed rendered.
- [ ] Check deployed pages against local pages: not done.
- [x] Confirm the legacy/original curriculum remains available as intended: `/legacy/`, archived with a banner.
- [x] Confirm that no sensitive credentials, tokens or personal data are exposed: grep for account IDs and key patterns finds only placeholders and AWS's documented example key, used on purpose in the leak labs.

## 8. AWS safety and cost review

- [x] All AWS exercises identify potentially billable resources: section 4 tables ("Billed while idle?").
- [x] Cost estimates or cost-awareness notes are reviewed: the cost agent per module.
- [x] Budget alerts and account safety guidance are linked where needed: 0.0; gates check the guardrails.
- [x] IAM instructions follow least privilege where practical: `gha-deploy`/`gha-plan` scoping, checked by `simulate-principal-policy` in the gates.
- [x] No learner is instructed to expose credentials or secrets: OIDC only; secrets via Secrets Manager or the CLI.
- [x] Cleanup instructions are provided for every lab that creates resources: section 9 and per-lab teardown in every module.
- [x] Cleanup verification is scoped to course-created resources: tags (`course`, `phase`, `env`), `check_tags.py`, plus all-region direct checks.
- [ ] Cleanup instructions and commands are tested: not against a real account yet (fix list #25).
- [x] Lab prerequisites and region assumptions are stated: every lab names its region; D4 (`us-east-1`).

## 9. Final acceptance — Phase 1 and Phase 2 integration

- [x] Every source module has a documented destination: `MAPPING.md`.
- [x] Every source learning objective is accounted for: `MAPPING.md`.
- [~] All Phase 1 modules are integrated and verified: integrated and reviewed; not human-verified.
- [~] All Phase 2 modules are integrated and verified: integrated and reviewed; not human-verified.
- [~] Both exit gates are integrated and tested: integrated; not run by a learner.
- [x] Phase 1 and Phase 2 navigation is complete: listed on the home page, with previous/next links (local build).
- [ ] Progress tracking is tested: needs a browser.
- [x] Website build succeeds.
- [ ] Deployed website is reviewed.
- [x] No unintended placeholders, missing modules or broken links remain (build link check; 28/28 modules).
- [x] Integration changes are committed to Git.
- [x] Integration audit is dated and recorded: this file and `PROGRESS.md`, 2026-12-16.

**Integration status:** Integrated and reviewed; **not yet verified** by a human run or a browser review.

**Audit date:** 2026-12-16 (repo and local build)

**Notes / unresolved issues:**
- Browser, mobile and deployed-site review not done.
- Every module still needs a human run end to end (`PROGRESS.md` #25).
