# Secret PLACEHOLDER only: Terraform creates the container, never the value,
# so no password ever lands in the Terraform state. Values are generated and
# written by ops/seed-secrets.sh; External Secrets Operator syncs them into k8s.
resource "aws_secretsmanager_secret" "campus" {
  name                    = "${var.prefix}/campus"
  description             = "campus-app: DB, ClickHouse, app and Grafana passwords (JSON keys)"
  recovery_window_in_days = 0 # allows destroy + re-apply with the same name
}
