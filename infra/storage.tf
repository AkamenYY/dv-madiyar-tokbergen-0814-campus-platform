# Two buckets: MySQL backups (expire after backup_retention_days) and app attachments.

resource "aws_s3_bucket" "backups" {
  bucket        = "${var.prefix}-backups"
  force_destroy = true
}

resource "aws_s3_bucket" "files" {
  bucket        = "${var.prefix}-files"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "all" {
  for_each                = { backups = aws_s3_bucket.backups.id, files = aws_s3_bucket.files.id }
  bucket                  = each.value
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "all" {
  for_each = { backups = aws_s3_bucket.backups.id, files = aws_s3_bucket.files.id }
  bucket   = each.value
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "all" {
  for_each = { backups = aws_s3_bucket.backups.id, files = aws_s3_bucket.files.id }
  bucket   = each.value
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket = aws_s3_bucket.backups.id

  rule {
    id     = "expire-mysql-dumps"
    status = "Enabled"
    filter {
      prefix = "mysql/"
    }
    expiration {
      days = var.backup_retention_days
    }
    noncurrent_version_expiration {
      noncurrent_days = 1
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
  bucket = aws_s3_bucket.files.id

  rule {
    id     = "cleanup-old-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 7
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}
