#!/bin/bash
# Copy the CURRENT Learner Lab session credentials (~/.aws/credentials, profile default) into the
# GitHub Actions secrets used by the ECR push step (LabRole is read-only on ECR, see ADR 0005).
# Lab credentials expire when the session ends: run this again after every "Start Lab".
# Values are never printed. Run on the laptop (needs aws + gh, logged in).
#
# usage: ops/gh-set-lab-creds.sh
set -euo pipefail
REPO="AkamenYY/dv-madiyar-tokbergen-0814-campus-platform"
case "${1:-}" in -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac

aws sts get-caller-identity --query Arn --output text >/dev/null \
  || { echo "ERROR: lab credentials do not work; copy them again from AWS Details" >&2; exit 1; }
for key in aws_access_key_id aws_secret_access_key aws_session_token; do
  value=$(aws configure get "$key") || { echo "ERROR: $key missing in ~/.aws/credentials" >&2; exit 1; }
  printf '%s' "$value" | gh secret set "$(echo "$key" | tr '[:lower:]' '[:upper:]')" --repo "$REPO"
done
gh secret list --repo "$REPO"
echo "GitHub secrets updated for $(aws sts get-caller-identity --query Arn --output text)"
