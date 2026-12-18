# Two buckets: MySQL backups (expire after backup_retention_days) and app attachments.
#
# Learner Lab's service control policy denies s3:GetBucketObjectLockConfiguration, and the
# aws_s3_bucket resource always reads it (apply fails with AccessDenied). So Terraform creates the
# buckets through the AWS CLI (terraform_data + local-exec, also on destroy) with public access
# blocked and SSE-S3 encryption, and manages the lifecycle rules as normal resources. ADR 0006.

locals {
  buckets = {
    backups = "${var.prefix}-backups"
    files   = "${var.prefix}-files"
  }
}

resource "terraform_data" "bucket" {
  for_each = local.buckets
  input    = { name = each.value, region = var.region }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      aws s3api head-bucket --bucket ${self.input.name} 2>/dev/null \
        || aws s3api create-bucket --bucket ${self.input.name} --region ${self.input.region}
      aws s3api put-public-access-block --bucket ${self.input.name} --public-access-block-configuration \
        BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
      aws s3api put-bucket-encryption --bucket ${self.input.name} --server-side-encryption-configuration \
        '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
    EOT
    interpreter = ["/bin/bash", "-c"]
  }

  provisioner "local-exec" {
    when        = destroy
    command     = "aws s3 rb s3://${self.input.name} --force --region ${self.input.region} || true"
    interpreter = ["/bin/bash", "-c"]
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket = terraform_data.bucket["backups"].output.name

  rule {
    id     = "expire-mysql-dumps"
    status = "Enabled"
    filter {
      prefix = "mysql/"
    }
    expiration {
      days = var.backup_retention_days
    }
  }

  rule {
    id     = "abort-failed-uploads"
    status = "Enabled"
    filter {}
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "files" {
  bucket = terraform_data.bucket["files"].output.name

  rule {
    id     = "abort-failed-uploads"
    status = "Enabled"
    filter {}
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}
