output "cluster_name" {
  value = module.service.cluster_name
}

output "service_name" {
  value = module.service.service_name
}

output "log_group" {
  value = module.service.log_group
}

output "get_public_ip" {
  description = "Run this to get the task's public IP (Fargate assigns it at runtime)."
  value       = "aws ecs describe-tasks --region ${var.region} --cluster ${module.service.cluster_name} --tasks $(aws ecs list-tasks --region ${var.region} --cluster ${module.service.cluster_name} --query 'taskArns[0]' --output text) --query \"tasks[0].attachments[0].details[?name=='networkInterfaceId'].value\" --output text | xargs -I{} aws ec2 describe-network-interfaces --region ${var.region} --network-interface-ids {} --query 'NetworkInterfaces[0].Association.PublicIp' --output text"
}
