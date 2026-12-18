# Guest Lectures — campus platform (CSS4003 DevOps 2 final project)

**Student:** Madiyar Tokbergen · **Variant prefix:** `dv-madiyar-tokbergen-0814` · **Cloud:** AWS (Academy Learner Lab, us-east-1)

A small FastAPI service whose items are **guest lectures**, deployed and operated end to end:
Terraform on AWS → 2-node k3s → self-hosted MySQL + ClickHouse → CI/CD with security gates →
Prometheus/Grafana alerts → Fluent Bit → CloudWatch Logs → backups to S3.

| | |
|---|---|
| App (prod) | `http://<elastic-ip>/` (`terraform output app_url`) |
| Staging | `http://staging.<ip-with-dashes>.nip.io/` |
| Grafana | `http://grafana.<ip-with-dashes>.nip.io/` — dashboards *Campus — Guest Lectures* and *Campus — analytics events* |
| Demo video | _link added in the report_ |

## Personal variant

| Field | Value | Where it is applied |
|---|---|---|
| theme | Guest lectures | `APP_NAME` in `k8s/overlays/*/configmap.yaml`, `ops/seed-lectures.sh` |
| resource_prefix | `dv-madiyar-tokbergen-0814` | `infra/variables.tf` (all AWS names), repo name, secret name |
| vpc_cidr | `10.240.0.0/16` | `infra/variables.tf`, `infra/network.tf` (public `10.240.1.0/24`, private `10.240.2.0/24`) |
| db_engine | mysql (self-hosted) | `k8s/database/mysql.yaml` (MySQL 8.4 StatefulSet) |
| clickhouse_required | yes | `k8s/database/clickhouse.yaml`, Grafana dashboard `clickhouse-events.json` |
| cluster | k3s-2-nodes | `infra/compute.tf`, `infra/templates/*.sh.tftpl` |
| logging_stack | cloud-logging-fluentbit | `k8s/platform/fluent-bit.yaml` → CloudWatch Logs (`infra/logging.tf`) |
| password_min_length | 13 | MySQL `validate_password.length` (`k8s/database/mysql.yaml`), `PASSWORD_MIN_LENGTH`, CI gate |
| password_require_symbol | no | `validate_password.special_char_count=0`, `PASSWORD_REQUIRE_SYMBOL=false`, CI gate |
| hpa_cpu_target | 50 % | `k8s/overlays/prod/hpa.yaml` |
| alert_error_rate_pct | 3 % | `k8s/platform/prometheus-rules.yaml` (`CampusHighErrorRate`) |
| alert_p95_ms | 700 ms | `k8s/platform/prometheus-rules.yaml` (`CampusHighLatencyP95`) |
| backup_cron_utc | `15 5 * * *` | `k8s/database/backup-cronjob.yaml` (`timeZone: Etc/UTC`) |
| backup_retention_days | 7 | S3 lifecycle in `infra/storage.tf` (`backup_retention_days`) |

## Architecture

```mermaid
flowchart LR
  user([Users]) -->|HTTP 80/443| eip[Elastic IP]
  subgraph aws[AWS us-east-1 · VPC 10.240.0.0/16]
    subgraph pub[public subnet 10.240.1.0/24]
      server[EC2 k3s server t3.large<br/>Traefik ingress · app pods<br/>Prometheus · Grafana · ESO<br/>NAT for private subnet<br/>GitHub self-hosted runner]
    end
    subgraph priv[private subnet 10.240.2.0/24 · no public IP]
      agent[EC2 k3s agent t3.medium<br/>MySQL 8.4 StatefulSet + PVC<br/>ClickHouse StatefulSet + PVC<br/>app pods]
    end
    ecr[(ECR<br/>SHA + semver tags)]
    sm[(Secrets Manager<br/>campus JSON secret)]
    s3b[(S3 backups<br/>7-day lifecycle)]
    s3f[(S3 attachments)]
    cw[(CloudWatch Logs<br/>7-day retention)]
  end
  eip --> server
  server <-->|k3s / flannel| agent
  agent -->|0.0.0.0/0 via NAT| server
  pr[Pull request] -->|lint, tests, 5 security gates| gha[GitHub-hosted runner]
  main[main / v* tag] -->|self-hosted runner| server
  server -->|push / pull| ecr
  server -. ESO .-> sm
  agent -->|CronJob 05:15 UTC| s3b
  server -->|Fluent Bit| cw
  agent -->|Fluent Bit| cw
```

- **Public:** only the k3s server's Elastic IP, ports **80/443**. No SSH (port 22 closed); admin access is
  **AWS Systems Manager Session Manager** through the instance role.
- **Private:** the agent node has no public IP; MySQL and ClickHouse run there (`nodeSelector campus/role=data`)
  and are only reachable inside the cluster. MySQL users are restricted to the pod network `10.42.%`.
- **No cloud keys** on VMs or in pods: they use `LabInstanceProfile` (IMDSv2, hop limit 2 so pods can use it).
  GitHub holds only the **short-lived Learner Lab session credentials**, used for one step (ECR push), because
  LabRole is read-only on ECR (ADR 0005). `ops/gh-set-lab-creds.sh` refreshes them every session.

## Repository layout

```
app/, tests/            the service (from the template) + password policy from the variant
infra/                  Terraform: VPC, subnets, firewall, EC2 + k3s bootstrap, ECR, S3, Secrets Manager, CloudWatch
k8s/base                Deployment (2 replicas, probes, limits), Service, Ingress
k8s/overlays/prod       namespace campus: HPA 50 %, PDB, ExternalSecret, ServiceMonitor, + k8s/database
k8s/overlays/staging    namespace campus-staging: 1 replica, SQLite (smoke environment)
k8s/database                MySQL + exporter, ClickHouse, backup CronJob, ExternalSecrets
k8s/platform            ClusterSecretStore, alert rules, Grafana dashboards, Fluent Bit, Helm values
ops/                    backup, restore, healthcheck, deploy, rollback, drills, rotation, demos
.github/workflows       ci.yml (PR gates), cd.yml (main → staging), release.yml (tag → prod), rollback.yml
docs/adr                architecture decisions
docs/postmortem         incident write-ups (rollback drill findings)
```

## Deploy from zero

Prerequisites (laptop / WSL): `aws` CLI v2, `terraform >= 1.10`, `git`, `gh`. Start the Learner Lab, copy
**AWS Details → AWS CLI** into `~/.aws/credentials`.

```bash
# 1. infrastructure (~5 min) + k3s bootstrap on the VMs (~5–8 min more)
infra/bootstrap.sh                                   # creates the S3 state bucket once
cd infra && terraform init -backend-config="bucket=dv-madiyar-tokbergen-0814-tfstate-<account-id>"
terraform apply
cd ..

# 2. secrets (values generated, never printed, never in git or Terraform state)
ops/seed-secrets.sh

# 3. on the k3s server: EC2 console → instance *k3s-server* → Connect → Session Manager
sudo -i
git clone https://github.com/AkamenYY/dv-madiyar-tokbergen-0814-campus-platform.git campus && cd campus
kubectl get nodes                                    # 2 nodes Ready
ops/install-platform.sh                              # ESO, Prometheus/Grafana, alerts, dashboards, Fluent Bit
ops/install-runner.sh <token>                        # GitHub → Settings → Actions → Runners → New runner
# back on the laptop: copy the current lab session credentials into GitHub secrets (every new session)
ops/gh-set-lab-creds.sh

# 4. deploy: push to main → staging; tag → production (needs approval)
git tag v1.0.0 && git push origin v1.0.0             # approve in GitHub → Actions → release
```

GitHub settings used: ruleset **protect-main** (PR required, 6 required checks, no force-push, no deletion) and
environment **production** with a required reviewer.

## Operations

| Task | Command (on the server, `sudo -i`, in `~/campus`) |
|---|---|
| Health check | `ops/healthcheck.sh http://<elastic-ip>` |
| Backup now | `ops/backup.sh now` (scheduled: CronJob `mysql-backup`, `15 5 * * *` UTC) |
| List / restore backups | `ops/restore.sh list` · `ops/restore.sh latest` |
| Rollback | GitHub → Actions → **rollback** → Run workflow, or `ops/rollback.sh prod [revision]` |
| Load test (HPA) | `ops/load-test.sh 3m 40` and `kubectl -n campus get hpa -w` |
| Node failure drill | `ops/node-drill.sh` |
| Rotate DB password | `ops/rotate-secret.sh` |
| Least-privilege proof | `ops/db-privileges-demo.sh` |
| Demo data | `ops/seed-lectures.sh http://<elastic-ip>` |

### Rollback

1. **Fast:** Actions → *rollback* → `prod` (needs the production approval) → `kubectl rollout undo` to the
   previous ReplicaSet. Optional revision number from `kubectl -n campus rollout history deploy/campus-app`.
2. **To a release:** re-run the *release* workflow of an older tag, or `ops/deploy.sh prod v1.0.0` on the server.
   Images are immutable in ECR, so an old tag is always exactly the old build.

### Logging

Fluent Bit (DaemonSet) tails `campus` and `campus-staging` container logs, merges the app's JSON fields
(`request_id`, `method`, `path`, `status`, `duration_ms`) and ships them to CloudWatch Logs group
`/dv-madiyar-tokbergen-0814/campus`. **Retention: 7 days** — enough to investigate an incident or a demo from
last week, small enough to stay far inside the free 5 GB, and the same horizon as the DB backups.

Follow one request (CloudWatch → Logs Insights, group `/dv-madiyar-tokbergen-0814/campus`):

```
fields @timestamp, kubernetes.pod_name, method, path, status, duration_ms
| filter request_id = "<x-request-id header value>"
| sort @timestamp asc
```

### Monitoring and alerts

kube-prometheus-stack scrapes the app (ServiceMonitor), nodes (node-exporter), Kubernetes objects
(kube-state-metrics) and MySQL (mysqld-exporter sidecar). Alert rules (`k8s/platform/prometheus-rules.yaml`):
5xx rate > **3 %**, p95 latency > **700 ms**, MySQL down, fewer than 2 replicas, failed backup job.
Dashboards are JSON in `k8s/platform/dashboards/`.

## Troubleshooting

| Symptom | Check / fix |
|---|---|
| Agent node not joining | On the agent (Session Manager): `sudo tail -n 50 /var/log/campus-bootstrap.log`. Needs NAT on the server: `systemctl status campus-nat` |
| Pods `ImagePullBackOff` | ECR token expired: `sudo systemctl start campus-ecr-refresh` on the server |
| Pods stuck `ContainerCreating` (secret not found) | `kubectl -n campus get externalsecret` — `SecretSynced`? Did you run `ops/seed-secrets.sh`? |
| `/readyz` returns 503 | `kubectl -n campus logs deploy/campus-app`; is `mysql-0` Ready? `kubectl -n campus get pods -o wide` |
| Learner Lab session ended | Start the lab again: VMs start, k3s, NAT and the ECR timer come back by themselves (Elastic IP keeps the address) |
| Runner offline | `cd /home/runner/actions-runner && ./svc.sh status` |
| No logs in CloudWatch | `kubectl -n logging logs ds/fluent-bit` (AccessDenied = instance role; nothing tailed = namespace pattern) |

## Cost and teardown

See [docs/cost.md](docs/cost.md). Teardown: `cd infra && terraform destroy` (everything, including ECR images,
buckets and the secret, is removed; state bucket stays). The destroy log is recorded in the report.

## Decisions

[docs/adr/](docs/adr/) — k3s on two EC2 VMs, NAT instance instead of NAT gateway, SQLite staging, External
Secrets with the instance role, self-hosted runner, CloudWatch via Fluent Bit, S3 buckets via the AWS CLI
(Learner Lab SCP).

[docs/postmortem/](docs/postmortem/) — incidents found during drills (0001: version label after rollback).

---

Original template documentation (app endpoints and env vars): [docs/app.md](docs/app.md).
