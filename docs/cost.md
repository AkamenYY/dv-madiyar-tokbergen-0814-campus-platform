# Cost estimate and teardown

Prices: AWS us-east-1 on-demand, checked from the AWS pricing pages (Dec 2026). Calculator:
<https://calculator.aws/> (estimate link added in the report).

| Resource | Size | Price | Per month 24/7 | Per lab hour |
|---|---|---|---|---|
| EC2 k3s server | t3.large | $0.0832/h | $60.74 | $0.083 |
| EC2 k3s agent | t3.medium | $0.0416/h | $30.37 | $0.042 |
| EBS gp3 | 2 × 30 GB | $0.08/GB-month | $4.80 | $0.007 |
| Elastic IP (public IPv4) | 1 | $0.005/h | $3.65 | $0.005 |
| Secrets Manager | 1 secret | $0.40/month | $0.40 | — |
| ECR storage | < 2 GB | $0.10/GB-month | < $0.20 | — |
| S3 (backups + files) | < 1 GB | $0.023/GB-month | < $0.05 | — |
| CloudWatch Logs | < 0.5 GB ingested | $0.50/GB | < $0.25 | — |
| NAT gateway | **not used** (ADR 0002) | $0.045/h | ($32.85 saved) | — |
| **Total** | | | **≈ $101/month** | **≈ $0.14/hour** |

Real usage: the lab runs only while working (≈ 10–15 hours in total) → **≈ $2** of Learner Lab credit.

## Teardown record

`terraform destroy` removes the VPC, both VMs, the Elastic IP, ECR (with images), both buckets (with objects),
the secret and the log group. Left on purpose: the Terraform state bucket (created by `infra/bootstrap.sh`).

| When (UTC) | What | Output |
|---|---|---|
| _fill in_ | `terraform destroy` + re-`apply` (reproducibility proof) | report section 13 |
| _fill in_ | final `terraform destroy` after the defence | report section 15 |
