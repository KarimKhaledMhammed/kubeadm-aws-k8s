resource "aws_instance" "control_plane" {
  ami                         = data.aws_ssm_parameter.al2023_ami.value
  instance_type               = var.instance_type
  subnet_id                   = local.selected_public_subnets[0]
  associate_public_ip_address = true
  key_name                    = var.key_name
  vpc_security_group_ids      = [aws_security_group.nodes.id]
  iam_instance_profile        = aws_iam_instance_profile.node.name

  user_data_base64 = base64encode(templatefile("${path.module}/scripts/control_plane.sh.tftpl", {
    aws_region              = var.aws_region
    cluster_name            = var.cluster_name
    join_parameter_name     = local.join_parameter_name
    pod_cidr                = var.pod_cidr
    service_cidr            = var.service_cidr
    calico_version          = var.calico_version
    cert_manager_version    = var.cert_manager_version
    ingress_nginx_version   = var.ingress_nginx_version
    ingress_http_node_port  = var.ingress_http_node_port
    ingress_https_node_port = var.ingress_https_node_port
    calico_custom_resources = base64encode(templatefile("${path.module}/k8s/calico-custom-resources.yaml.tftpl", {
      pod_cidr = var.pod_cidr
    }))
    clusterissuer_manifest = base64encode(templatefile("${path.module}/k8s/clusterissuer.yaml.tftpl", {
      letsencrypt_email = var.letsencrypt_email
      aws_region        = var.aws_region
      hosted_zone_id    = data.aws_route53_zone.selected.zone_id
    }))
    sample_app_manifest = base64encode(templatefile("${path.module}/k8s/sample-app.yaml.tftpl", {
      fqdn = local.fqdn
    }))
  }))

  root_block_device {
    volume_size = 40
    volume_type = "gp3"
  }

  tags = merge(local.tags, {
    Name = "${var.cluster_name}-control-plane"
    Role = "control-plane"
  })

  depends_on = [
    aws_iam_role_policy_attachment.node,
    aws_iam_role_policy_attachment.ssm_managed_instance_core
  ]
}

resource "aws_instance" "worker" {
  ami                         = data.aws_ssm_parameter.al2023_ami.value
  instance_type               = var.instance_type
  subnet_id                   = local.selected_public_subnets[min(1, length(local.selected_public_subnets) - 1)]
  associate_public_ip_address = true
  key_name                    = var.key_name
  vpc_security_group_ids      = [aws_security_group.nodes.id]
  iam_instance_profile        = aws_iam_instance_profile.node.name

  user_data_base64 = base64encode(templatefile("${path.module}/scripts/worker.sh.tftpl", {
    aws_region          = var.aws_region
    join_parameter_name = local.join_parameter_name
  }))

  root_block_device {
    volume_size = 40
    volume_type = "gp3"
  }

  tags = merge(local.tags, {
    Name = "${var.cluster_name}-worker"
    Role = "worker"
  })

  depends_on = [
    aws_instance.control_plane,
    aws_iam_role_policy_attachment.node,
    aws_iam_role_policy_attachment.ssm_managed_instance_core
  ]
}
