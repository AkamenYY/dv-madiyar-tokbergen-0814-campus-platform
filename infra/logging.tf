# Central log store for the cloud-logging-fluentbit variant.
# Fluent Bit (k8s/platform/fluent-bit.yaml) ships container logs here.
resource "aws_cloudwatch_log_group" "campus" {
  name              = "/${var.prefix}/campus"
  retention_in_days = var.log_retention_days
}
