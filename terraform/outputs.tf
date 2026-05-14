output "alb_dns_name" {
  description = "Load balancer URL — use this to hit the API in dev"
  value       = "http://${aws_lb.app.dns_name}"
}

output "ecr_repository_url" {
  description = "ECR URL used by the pipeline to push the image"
  value       = aws_ecr_repository.app.repository_url
}

output "ecs_cluster_name" {
  description = "ECS cluster name"
  value       = aws_ecs_cluster.poc.name
}

output "health_check_url" {
  description = "Direct URL to the AI pipeline health check endpoint"
  value       = "http://${aws_lb.app.dns_name}/api/v1/admin/users/health"
}
