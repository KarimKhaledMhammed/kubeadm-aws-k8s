resource "aws_security_group" "nodes" {
  name        = "${var.cluster_name}-nodes"
  description = "kubeadm control-plane and worker node traffic"
  vpc_id      = var.vpc_id
  tags        = merge(local.tags, { Name = "${var.cluster_name}-nodes" })
}

resource "aws_security_group_rule" "ssh_admin" {
  type              = "ingress"
  security_group_id = aws_security_group.nodes.id
  description       = "SSH from admin CIDR"
  protocol          = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_blocks       = [var.admin_cidr]
}

resource "aws_security_group_rule" "kube_api_admin" {
  type              = "ingress"
  security_group_id = aws_security_group.nodes.id
  description       = "Kubernetes API from admin CIDR"
  protocol          = "tcp"
  from_port         = 6443
  to_port           = 6443
  cidr_blocks       = [var.admin_cidr]
}

resource "aws_security_group_rule" "kube_api_nodes" {
  type                     = "ingress"
  security_group_id        = aws_security_group.nodes.id
  description              = "Kubernetes API from cluster nodes"
  protocol                 = "tcp"
  from_port                = 6443
  to_port                  = 6443
  source_security_group_id = aws_security_group.nodes.id
}

resource "aws_security_group_rule" "kubelet_nodes" {
  type                     = "ingress"
  security_group_id        = aws_security_group.nodes.id
  description              = "Kubelet API between nodes"
  protocol                 = "tcp"
  from_port                = 10250
  to_port                  = 10250
  source_security_group_id = aws_security_group.nodes.id
}

resource "aws_security_group_rule" "etcd_control_plane_self" {
  type                     = "ingress"
  security_group_id        = aws_security_group.nodes.id
  description              = "etcd client and peer ports on control-plane node"
  protocol                 = "tcp"
  from_port                = 2379
  to_port                  = 2380
  source_security_group_id = aws_security_group.nodes.id
}

resource "aws_security_group_rule" "calico_bgp" {
  type                     = "ingress"
  security_group_id        = aws_security_group.nodes.id
  description              = "Calico BGP between nodes"
  protocol                 = "tcp"
  from_port                = 179
  to_port                  = 179
  source_security_group_id = aws_security_group.nodes.id
}

resource "aws_security_group_rule" "calico_vxlan" {
  type                     = "ingress"
  security_group_id        = aws_security_group.nodes.id
  description              = "Calico VXLAN between nodes"
  protocol                 = "udp"
  from_port                = 4789
  to_port                  = 4789
  source_security_group_id = aws_security_group.nodes.id
}

resource "aws_security_group_rule" "calico_typha" {
  type                     = "ingress"
  security_group_id        = aws_security_group.nodes.id
  description              = "Calico Typha, if enabled by Calico operator"
  protocol                 = "tcp"
  from_port                = 5473
  to_port                  = 5473
  source_security_group_id = aws_security_group.nodes.id
}

resource "aws_security_group_rule" "calico_ipip" {
  type                     = "ingress"
  security_group_id        = aws_security_group.nodes.id
  description              = "Calico IP-in-IP encapsulation"
  protocol                 = "4"
  from_port                = 0
  to_port                  = 0
  source_security_group_id = aws_security_group.nodes.id
}

resource "aws_security_group_rule" "ingress_http_nodeport" {
  type              = "ingress"
  security_group_id = aws_security_group.nodes.id
  description       = "NLB/client-preserved HTTP traffic to ingress-nginx fixed NodePort"
  protocol          = "tcp"
  from_port         = var.ingress_http_node_port
  to_port           = var.ingress_http_node_port
  cidr_blocks       = ["0.0.0.0/0"]
  ipv6_cidr_blocks  = ["::/0"]
}

resource "aws_security_group_rule" "ingress_https_nodeport" {
  type              = "ingress"
  security_group_id = aws_security_group.nodes.id
  description       = "NLB/client-preserved HTTPS traffic to ingress-nginx fixed NodePort"
  protocol          = "tcp"
  from_port         = var.ingress_https_node_port
  to_port           = var.ingress_https_node_port
  cidr_blocks       = ["0.0.0.0/0"]
  ipv6_cidr_blocks  = ["::/0"]
}

resource "aws_security_group_rule" "egress_all" {
  type              = "egress"
  security_group_id = aws_security_group.nodes.id
  description       = "Outbound internet and AWS API access"
  protocol          = "-1"
  from_port         = 0
  to_port           = 0
  cidr_blocks       = ["0.0.0.0/0"]
  ipv6_cidr_blocks  = ["::/0"]
}
