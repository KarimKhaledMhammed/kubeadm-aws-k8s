data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "node" {
  name               = "${var.cluster_name}-node-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
  tags               = local.tags
}

resource "aws_iam_role_policy_attachment" "ssm_managed_instance_core" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

data "aws_iam_policy_document" "node" {
  statement {
    sid = "KubeadmJoinCommandParameter"
    actions = [
      "ssm:GetParameter",
      "ssm:PutParameter",
      "ssm:DeleteParameter",
      "ssm:AddTagsToResource"
    ]
    resources = [
      "arn:aws:ssm:${var.aws_region}:*:parameter${local.join_parameter_name}"
    ]
  }

  statement {
    sid = "SecureStringKmsAccess"
    actions = [
      "kms:Decrypt",
      "kms:Encrypt",
      "kms:GenerateDataKey",
      "kms:DescribeKey"
    ]
    resources = ["*"]
  }

  # cert-manager uses the EC2 instance profile's ambient AWS credentials for Route53 DNS-01.
  statement {
    sid       = "Route53Dns01Changes"
    actions   = ["route53:ChangeResourceRecordSets"]
    resources = [data.aws_route53_zone.selected.arn]
  }

  statement {
    sid = "Route53Dns01Read"
    actions = [
      "route53:GetChange",
      "route53:ListHostedZonesByName",
      "route53:ListResourceRecordSets"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "node" {
  name   = "${var.cluster_name}-node-policy"
  policy = data.aws_iam_policy_document.node.json
  tags   = local.tags
}

resource "aws_iam_role_policy_attachment" "node" {
  role       = aws_iam_role.node.name
  policy_arn = aws_iam_policy.node.arn
}

resource "aws_iam_instance_profile" "node" {
  name = "${var.cluster_name}-node-profile"
  role = aws_iam_role.node.name
  tags = local.tags
}
