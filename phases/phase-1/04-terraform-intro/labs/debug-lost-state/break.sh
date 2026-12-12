#!/usr/bin/env bash
# Module 1.4 debugging lab: "Terraform wants to create something that already exists".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# It simulates a new laptop (or a deleted folder): your Terraform state for infra/bootstrap is moved
# out of the way, to ~/adp-tfstate-backup, and nothing else changes. The AWS resources stay exactly as they are.
# Nothing is created in AWS, so there is no cost. Your backup is restored only if YOU copy it back.
set -euo pipefail

DIR="$HOME/aws-devops-platform/infra/bootstrap"
BACKUP="$HOME/adp-tfstate-backup"

[ -f "$DIR/terraform.tfstate" ] || { echo "No $DIR/terraform.tfstate: do Labs 2-5 first (terraform apply)." >&2; exit 1; }
[ -e "$BACKUP" ] && { echo "$BACKUP already exists. Restore or remove it first (see the module)." >&2; exit 1; }

mkdir -p "$BACKUP"
mv "$DIR/terraform.tfstate" "$BACKUP/"
[ -f "$DIR/terraform.tfstate.backup" ] && mv "$DIR/terraform.tfstate.backup" "$BACKUP/"

echo "Done. Your state is now in $BACKUP (keep it until the lab is over)." >&2
echo "Now, as if you'd just cloned the repo on a new laptop:" >&2
echo "  cd ~/aws-devops-platform/infra/bootstrap && terraform plan" >&2
