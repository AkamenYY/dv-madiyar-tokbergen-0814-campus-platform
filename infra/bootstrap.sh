#!/bin/bash
# One-time setup of the Terraform state bucket (chicken-and-egg: Terraform can't store
# its state in a bucket it creates itself). Run from your laptop with Learner Lab credentials.
#   usage: infra/bootstrap.sh
set -euo pipefail

PREFIX="dv-madiyar-tokbergen-0814"
REGION="us-east-1"

if ! ACCOUNT=$(aws sts get-caller-identity --query Account --output text 2>/dev/null); then
  echo "ERROR: AWS credentials not working. Copy them from Learner Lab -> AWS Details -> AWS CLI into ~/.aws/credentials" >&2
  exit 1
fi
BUCKET="$PREFIX-tfstate-$ACCOUNT"

if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  echo "state bucket $BUCKET already exists"
else
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null
  aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
  aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
  aws s3api put-bucket-encryption --bucket "$BUCKET" --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
  echo "created state bucket $BUCKET"
fi

echo
echo "next:  cd infra && terraform init -backend-config=\"bucket=$BUCKET\" && terraform apply"
