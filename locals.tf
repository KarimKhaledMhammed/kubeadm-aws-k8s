locals {
  fqdn                    = "${var.subdomain}.${var.domain_name}"
  join_parameter_name     = "/kubeadm-clusters/${var.cluster_name}/join-command"
  selected_public_subnets = slice(sort(data.aws_subnets.public.ids), 0, min(2, length(data.aws_subnets.public.ids)))

  tags = merge(var.common_tags, {
    Project = var.cluster_name
  })
}
