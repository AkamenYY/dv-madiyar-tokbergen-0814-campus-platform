# Changelog

All notable changes. Format: [Keep a Changelog](https://keepachangelog.com/), versions: [SemVer](https://semver.org/).

## [1.2.0] — 2026-12-18
### Added
- Home page shows how many guest lectures are scheduled ("Upcoming guest lectures (N)").

## [1.1.1] — 2026-12-18
### Fixed
- After `kubectl rollout undo`, `/info` reported the newer version: release metadata (`APP_VERSION`, `GIT_SHA`)
  moved from the ConfigMap to the pod template, so it rolls back with the image (postmortem 0001).

## [1.1.0] — 2026-12-18
### Added
- Home page lists the upcoming guest lectures from the database (HTML-escaped; still renders if the DB is down).
### Fixed
- Terraform: S3 buckets are created through the AWS CLI because the Learner Lab SCP denies
  `s3:GetBucketObjectLockConfiguration` (ADR 0006).

## [1.0.0] — 2026-12-18
First production release (approved deployment to namespace `campus`).
### Added
- Terraform: VPC 10.240.0.0/16, public/private subnets, NAT instance, 2 EC2 k3s nodes, ECR, S3 with lifecycle,
  Secrets Manager placeholder, CloudWatch log group.
- Kubernetes: app (2 replicas, probes, limits, HPA 50 %, PDB, ingress), MySQL 8.4 with least-privilege users and
  password policy, ClickHouse, backup CronJob `15 5 * * *` UTC.
- CD: main → staging (SHA tag), `v*` tag → production with approval, manual rollback workflow.
- Monitoring: kube-prometheus-stack, alert rules (5xx > 3 %, p95 > 700 ms, DB down, replicas, backup),
  Grafana dashboards (RED + pods/nodes/DB, ClickHouse events). Logging: Fluent Bit → CloudWatch Logs (7 days).
- Ops scripts: backup, restore, healthcheck, deploy, rollback, load test, node drill, secret rotation.
- README runbook, ADRs 0001–0006, cost estimate.
### Changed
- Smaller image: no `google-cloud-storage`, no `.pyc` files; CI actions bumped to Node 24 versions.

## [0.2.0] — 2026-12-18
### Added
- CI security gates: gitleaks (full history), Trivy (HIGH/CRITICAL), pip-audit, checkov, password policy.

## [0.1.0] — 2026-12-18
### Added
- Password policy from the variant: minimum 13 characters, symbol not required.
