#!/bin/bash
# Deploy campus-app to staging or production. Used by the CD workflows on the self-hosted
# runner (k3s server); can also be run by hand there for a manual deploy.
#
# usage: ops/deploy.sh <staging|prod> <image-tag> [git-sha]
#   image-tag = git SHA (staging) or semver tag like v1.0.0 (prod). Never "latest".
set -euo pipefail
# shellcheck source=ops/lib.sh
source "$(dirname "$0")/lib.sh"
cd "$(dirname "$0")/.."

ENV="${1:-}"; TAG="${2:-}"; SHA="${3:-${GITHUB_SHA:-unknown}}"
[ -n "$ENV" ] && [ -n "$TAG" ] || { sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
[ "$TAG" != "latest" ] || die "refusing to deploy :latest"
case "$ENV" in
  prod) NS=campus ;;
  staging) NS=campus-staging ;;
  *) die "environment must be staging or prod" ;;
esac

ACCOUNT=$("$AWS" sts get-caller-identity --query Account --output text)
REGISTRY="$ACCOUNT.dkr.ecr.$REGION.amazonaws.com"
IMAGE="$REGISTRY/$ECR_NAME:$TAG"
"$AWS" ecr describe-images --repository-name "$ECR_NAME" --image-ids "imageTag=$TAG" >/dev/null \
  || die "image $IMAGE not found in ECR"
DASHED=$(dashed_ip)

log "deploying $IMAGE to $ENV (namespace $NS)"
kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$NS" create secret docker-registry ecr-pull --docker-server="$REGISTRY" --docker-username=AWS \
  --docker-password="$("$AWS" ecr get-login-password)" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
if [ "$ENV" = prod ]; then
  kubectl -n "$NS" create configmap ops-scripts --from-file=backup.sh=ops/backup.sh \
    --dry-run=client -o yaml | kubectl apply -f -
fi

kubectl kustomize "k8s/overlays/$ENV" \
  | sed -e "s#CAMPUS_IMAGE#$IMAGE#g" -e "s#APP_VERSION_VALUE#$TAG#g" -e "s#GIT_SHA_VALUE#$SHA#g" \
        -e "s#STAGING_HOST#staging.$DASHED.nip.io#g" \
  | kubectl apply -f -

kubectl -n "$NS" annotate deployment/campus-app --overwrite \
  kubernetes.io/change-cause="deploy $TAG (git $SHA) by ${GITHUB_ACTOR:-$USER}"
kubectl -n "$NS" rollout status deployment/campus-app --timeout=10m

# health check through Traefik on the node's private IP (no hairpin through the Elastic IP)
if [ "$ENV" = prod ]; then URL="http://$(public_ip)"; HOST=""; else URL="http://staging.$DASHED.nip.io"; HOST="staging.$DASHED.nip.io"; fi
for _ in $(seq 1 12); do ops/healthcheck.sh "http://$(local_ip)" "$HOST" >/dev/null && break; sleep 5; done
ops/healthcheck.sh "http://$(local_ip)" "$HOST"
kubectl -n "$NS" rollout history deployment/campus-app | tail -n 5
log "deployed $TAG to $ENV: $URL"
