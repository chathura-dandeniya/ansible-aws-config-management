output "instance_public_ips" {
  description = "Public IP addresses of Ansible-managed EC2 instances"
  value       = aws_instance.ansible_targets[*].public_ip
}

output "instance_ids" {
  description = "EC2 instance IDs"
  value       = aws_instance.ansible_targets[*].id
}

output "ssh_connection_strings" {
  description = "SSH commands to verify connectivity (used by Ansible)"
  value = [
    for ip in aws_instance.ansible_targets[*].public_ip :
    "ssh -i ~/.ssh/id_rsa ubuntu@${ip}"
  ]
}