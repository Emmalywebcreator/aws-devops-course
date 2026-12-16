# Demo script (under 5 minutes)

<!-- Module 3.6, Lab 7. Rehearse once. Bring dev and staging up first; have these terminals and tabs ready:
     the README diagram, a PR with checks, the Actions tab, a terminal in the repo, the alarm inbox, the dashboard. -->

| Time | Segment | Show | Say (one or two sentences) |
|---|---|---|---|
| 0:00–0:30 | The architecture | README diagram | What it is; request path; release path; dev, staging, prod as a plan |
| 0:30–1:30 | A change, checked | An open PR: CI, `security`, `terraform` plan matrix | What each check would stop |
| 1:30–2:30 | A release | Merge → Deploy run → `curl :8080/version` → `./scripts/approve.sh dev continue` → `/version` | Blue/green, a person approves, the bake |
| 2:30–4:00 | A failure | A failure flag (e.g. `ERROR_RATE`), traffic (to `app_url` if you did the HTTPS track), the alarm email, the rollback or runbook fix | Detection time, who's told, how it recovers |
| 4:00–4:45 | The bill and the teardown | `python3 scripts/cost_report.py`, `./scripts/tf_plan.sh prod \| tail -3`, `./scripts/teardown.sh dev`, `--leftovers` | Cost per day; prod as a plan; nothing left |

Tips: speed up waits in editing (or cut to "two minutes later"); zoom the terminal font; hide your account ID
(the `sed` trick, or crop). Never show the API key or your email inbox's other mail.
