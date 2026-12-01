variable "aws_region" {
  description = "AWS region for the optional cloud GPU VM"
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Cluster name prefix for cloud resources"
  type        = string
  default     = "mini-hpc"
}

variable "instance_type" {
  description = "GPU-enabled EC2 instance type"
  type        = string
  default     = "g4dn.xlarge"
}

variable "ami_id" {
  description = "AlmaLinux 9 or Rocky Linux 9 AMI ID"
  type        = string
  default     = "ami-0c7217cdde317cfec"
}

variable "allowed_ssh_cidr" {
  description = "CIDR block allowed to SSH into the GPU node"
  type        = string
  default     = "10.0.0.0/8"
}
