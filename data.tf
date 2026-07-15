data "aws_vpc" "selected" {
  id = var.vpc_id
}

# Public subnet auto-discovery fallback: use subnets in the existing VPC that map public IPs on launch.
# This avoids hardcoding subnet IDs while still ensuring instances receive public addresses.
data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [var.vpc_id]
  }

  filter {
    name   = "map-public-ip-on-launch"
    values = ["true"]
  }
}

data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_route53_zone" "selected" {
  name         = "${var.domain_name}."
  private_zone = false
}
