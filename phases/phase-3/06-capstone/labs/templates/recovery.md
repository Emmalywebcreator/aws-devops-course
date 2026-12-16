# Backup and recovery

<!-- Module 3.6, Lab 5. Copy to docs/recovery.md. For each thing that holds state: where it lives, what protects
     it, how long that protection lasts, and the EXACT restore command, tested where you can. -->

The app keeps orders in memory, by design: a restart loses them (1.1). Everything below is what describes and
runs the platform.

| State | Where it lives | What protects it | Restore (exact commands) | Practised? |
|---|---|---|---|---|
| Terraform state, per env | `s3://tfstate-<account-id>-us-east-1/envs/<env>/terraform.tfstate` | | | Lab 5 drill |
| Bootstrap's Terraform state | | | | |
| Container images | | | | 2.5 Lab 4 |
| The API key | | | | 3.2 incident |
| Code, workflows, configuration | | | | |
| DNS and certificates (HTTPS track) | | | | |

## What I can't recover

<!-- Be explicit: e.g. bootstrap's local state if the laptop is lost (ADR 0005), orders (in memory). -->
