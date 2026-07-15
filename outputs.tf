output "control_plane_public_ip" {
  description = "Public IPv4 address of the kubeadm control-plane node."
  value       = aws_instance.control_plane.public_ip
}

output "worker_public_ip" {
  description = "Public IPv4 address of the kubeadm worker node."
  value       = aws_instance.worker.public_ip
}

output "nlb_dns_name" {
  description = "DNS name of the Terraform-managed Network Load Balancer."
  value       = aws_lb.ingress.dns_name
}

output "https_url" {
  description = "Final HTTPS URL for the sample ingress."
  value       = "https://${local.fqdn}"
}

output "kubeadm_join_info_location" {
  description = "SSM SecureString parameter containing the temporary kubeadm join command."
  value       = local.join_parameter_name
}

output "route53_record_fqdn" {
  description = "Route53 record created for ingress."
  value       = aws_route53_record.ingress.fqdn
}
