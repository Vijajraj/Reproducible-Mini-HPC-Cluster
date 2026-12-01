output "gpu_instance_id" {
  description = "ID of the optional cloud GPU instance"
  value       = aws_instance.hpc_gpu_node.id
}

output "gpu_instance_public_ip" {
  description = "Public IP of the optional cloud GPU instance"
  value       = aws_instance.hpc_gpu_node.public_ip
}
