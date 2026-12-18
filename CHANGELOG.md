# Changelog

All notable changes. Format: [Keep a Changelog](https://keepachangelog.com/), versions: [SemVer](https://semver.org/).

## [1.2.0] — 2026-12-18
### Changed
- Smaller image: no `google-cloud-storage` (AWS deployment), no `.pyc` files, CI actions bumped to Node 24 versions.
### Added
- README runbook, ADRs 0001–0005, cost estimate.

## [1.1.0] — 2026-12-18
### Added
- Monitoring: kube-prometheus-stack values, alert rules (5xx > 3 %, p95 > 700 ms, DB down, replicas, backup),
  Grafana dashboards (RED + pods/nodes/DB, ClickHouse events).
- Logging: Fluent Bit DaemonSet → CloudWatch Logs, 7-day retention.

## [1.0.0] — 2026-12-18
### Added
- Terraform: VPC 10.240.0.0/16, public/private subnets, NAT instance, 2 EC2 k3s nodes, ECR, S3 with lifecycle,
  Secrets Manager placeholder, CloudWatch log group.
- Kubernetes: app (2 replicas, probes, limits, HPA 50 %, PDB, ingress), MySQL 8.4 with least-privilege users and
  password policy, ClickHouse, backup CronJob `15 5 * * *` UTC.
- CD: main → staging (SHA tag), `v*` tag → production with approval, manual rollback workflow.
- Ops scripts: backup, restore, healthcheck, deploy, rollback, load test, node drill, secret rotation.

## [0.2.0] — 2026-12-18
### Added
- CI security gates: gitleaks (full history), Trivy (HIGH/CRITICAL), pip-audit, checkov, password policy.

## [0.1.0] — 2026-12-18
### Added
- Password policy from the variant: minimum 13 characters, symbol not required.
