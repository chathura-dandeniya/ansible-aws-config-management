####################################
# AWS Configuration
####################################
variable "aws_region" {
  description = "AWS region where infrastructure will be provisioned"
  type        = string
  default     = "us-east-1"
}

####################################
# EC2 Configuration
####################################
variable "instance_type" {
  description = "EC2 instance type for Ansible-managed nodes"
  type        = string
  default     = "t2.micro"

  validation {
    condition     = contains(["t2.micro", "t3.micro", "t3.small"], var.instance_type)
    error_message = "Instance type must be t2.micro, t3.micro, or t3.small (Free Tier eligible)."
  }
}

variable "instance_count" {
  description = "Number of EC2 instances to provision as Ansible managed nodes"
  type        = number
  default     = 2
}

####################################
# SSH Key Configuration
####################################
variable "public_key_path" {
  description = "Path to the local SSH public key uploaded to AWS as a key pair"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

####################################
# Security Configuration
####################################
variable "my_ip_cidr" {
  description = "Your local machine IP in CIDR format for SSH access (e.g. 203.0.113.5/32)"
  type        = string

  validation {
    condition     = can(cidrhost(var.my_ip_cidr, 0))
    error_message = "Must be a valid CIDR block, e.g. 203.0.113.5/32"
  }
}

####################################
# Project Tagging
####################################
variable "project_name" {
  description = "Project name used for tagging all AWS resources"
  type        = string
  default     = "ansible-config-management"
}

variable "environment" {
  description = "Deployment environment (used in tags and Ansible group_vars)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}