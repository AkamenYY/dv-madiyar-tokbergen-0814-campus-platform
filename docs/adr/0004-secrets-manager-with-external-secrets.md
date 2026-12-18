# 0004 — AWS Secrets Manager + External Secrets Operator, no keys anywhere

**Status:** accepted

**Context.** Nothing secret may be in git, images, Terraform state or CI logs. Learner Lab can't create IAM
users or roles, but every VM has `LabInstanceProfile`.

**Decision.** Terraform creates only the secret *container* `dv-madiyar-tokbergen-0814/campus`. `ops/seed-secrets.sh`
generates all passwords (policy-compliant: ≥13 chars, mixed case, digit) and stores them as one JSON value.
External Secrets Operator reads it with the instance role (IMDSv2, hop limit 2) and creates the k8s Secrets
(refresh every minute). The app reads secrets from files (`*_FILE`). Rotation (`ops/rotate-secret.sh`) uses
MySQL dual passwords (`RETAIN CURRENT PASSWORD`) so there is no downtime.

**Alternatives.** Sealed Secrets (secret still in git, encrypted); a manual `kubectl create secret`
(no single source of truth, no rotation); SSM Parameter Store (free, but no JSON secret + rotation story).

**Consequences.** One place to change a password; rotation is a script, not a redeploy. Every pod on the nodes
could in theory use the instance role (no per-pod IAM in Learner Lab) — accepted, documented risk.
