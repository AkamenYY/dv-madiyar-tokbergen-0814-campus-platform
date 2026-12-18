# 0006 — S3 buckets are created by Terraform through the AWS CLI

**Status:** accepted

**Context.** The first `terraform apply` in Learner Lab failed on both buckets:
`s3:GetBucketObjectLockConfiguration ... explicit deny in a service control policy`. The `aws_s3_bucket`
resource reads the Object Lock setting on every create/refresh, and the AWS Academy organisation denies that call.
The buckets were created, but Terraform could not track them.

**Decision.** `infra/storage.tf` creates each bucket with a `terraform_data` resource whose `local-exec`
provisioner runs `aws s3api create-bucket` (idempotent: skips an existing bucket), blocks public access and sets
SSE-S3 encryption; a destroy-time provisioner runs `aws s3 rb --force`. The lifecycle rules (MySQL dumps expire after
`backup_retention_days` = 7) stay normal `aws_s3_bucket_lifecycle_configuration` resources. The two tainted
`aws_s3_bucket` entries were removed from state with `terraform state rm` and adopted by the new resources.

**Alternatives.** Pinning an old AWS provider (unknown which versions skip the read, would downgrade everything);
CloudFormation stack for the buckets (cannot delete non-empty buckets on destroy); creating buckets by hand (not IaC).

**Consequences.** Buckets are still created and destroyed by `terraform apply/destroy`, but drift in their
settings is not detected by `terraform plan`. Versioning is off (a versioned bucket can't be removed by
`s3 rb --force`); backups are protected by the 7-day history of daily dumps instead.
