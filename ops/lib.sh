#!/bin/bash
# shellcheck disable=SC2034
# shared helpers for ops/*.sh (sourced, not executed)
PREFIX="dv-madiyar-tokbergen-0814"
REGION="us-east-1"
SECRET_ID="$PREFIX/campus"
ECR_NAME="$PREFIX-campus-app"
AWS="${AWS:-aws}"
command -v "$AWS" >/dev/null 2>&1 || AWS=/snap/bin/aws
export AWS_DEFAULT_REGION="$REGION"

die() { echo "ERROR: $*" >&2; exit 1; }
log() { echo "[$(date -u +%H:%M:%S)] $*"; }

# EC2 metadata (IMDSv2)
imds() {
  local token
  token=$(curl -sf -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 300") \
    || die "IMDS not reachable: run this on the k3s server"
  curl -sf -H "X-aws-ec2-metadata-token: $token" "http://169.254.169.254/latest/meta-data/$1"
}

public_ip() { imds public-ipv4; }
local_ip() { imds local-ipv4; }
dashed_ip() { public_ip | tr . -; }

# password that passes the variant policy (>=13, upper+lower+digit, symbol not required) and is URL-safe
gen_password() {
  local p
  p=$(openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | head -c 24)
  echo "Gl${p}7"
}
