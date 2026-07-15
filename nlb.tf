resource "aws_lb" "ingress" {
  name               = substr(replace("${var.cluster_name}-ingress", "_", "-"), 0, 32)
  load_balancer_type = "network"
  internal           = false
  subnets            = local.selected_public_subnets

  tags = merge(local.tags, {
    Name = "${var.cluster_name}-ingress"
  })
}

resource "aws_lb_target_group" "http" {
  name        = substr(replace("${var.cluster_name}-http", "_", "-"), 0, 32)
  port        = var.ingress_http_node_port
  protocol    = "TCP"
  target_type = "instance"
  vpc_id      = var.vpc_id

  health_check {
    protocol = "TCP"
    port     = "traffic-port"
  }

  tags = local.tags
}

resource "aws_lb_target_group" "https" {
  name        = substr(replace("${var.cluster_name}-https", "_", "-"), 0, 32)
  port        = var.ingress_https_node_port
  protocol    = "TCP"
  target_type = "instance"
  vpc_id      = var.vpc_id

  health_check {
    protocol = "TCP"
    port     = "traffic-port"
  }

  tags = local.tags
}

resource "aws_lb_target_group_attachment" "http_control_plane" {
  target_group_arn = aws_lb_target_group.http.arn
  target_id        = aws_instance.control_plane.id
  port             = var.ingress_http_node_port
}

resource "aws_lb_target_group_attachment" "http_worker" {
  target_group_arn = aws_lb_target_group.http.arn
  target_id        = aws_instance.worker.id
  port             = var.ingress_http_node_port
}

resource "aws_lb_target_group_attachment" "https_control_plane" {
  target_group_arn = aws_lb_target_group.https.arn
  target_id        = aws_instance.control_plane.id
  port             = var.ingress_https_node_port
}

resource "aws_lb_target_group_attachment" "https_worker" {
  target_group_arn = aws_lb_target_group.https.arn
  target_id        = aws_instance.worker.id
  port             = var.ingress_https_node_port
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.ingress.arn
  port              = 80
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.http.arn
  }
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.ingress.arn
  port              = 443
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.https.arn
  }
}
