# Optional throwaway instance to prove the network works from the inside:
# private subnet, no public IP, no SSH, no key pair. Reach it with SSM Session Manager.
# Turn it off (enable_test_instance = false) once Phase 1 is verified.

data "aws_ssm_parameter" "al2023_arm64" {
  count = var.enable_test_instance ? 1 : 0
  name  = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "test_instance" {
  count = var.enable_test_instance ? 1 : 0

  name               = "${var.project}-network-test"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "test_instance_ssm" {
  count = var.enable_test_instance ? 1 : 0

  role       = aws_iam_role.test_instance[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "test_instance" {
  count = var.enable_test_instance ? 1 : 0

  name = "${var.project}-network-test"
  role = aws_iam_role.test_instance[0].name
}

# No ingress at all. Session Manager connects outbound from the instance.
resource "aws_security_group" "test_instance" {
  count = var.enable_test_instance ? 1 : 0

  name_prefix = "${var.project}-network-test-"
  description = "Network test instance: egress only"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${var.project}-network-test" }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_egress_rule" "test_instance_all" {
  count = var.enable_test_instance ? 1 : 0

  security_group_id = aws_security_group.test_instance[0].id
  description       = "All outbound, to test NAT and endpoints"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_instance" "test" {
  count = var.enable_test_instance ? 1 : 0

  ami                         = data.aws_ssm_parameter.al2023_arm64[0].insecure_value
  instance_type               = "t4g.nano"
  subnet_id                   = aws_subnet.app[local.azs[0]].id
  vpc_security_group_ids      = [aws_security_group.test_instance[0].id]
  iam_instance_profile        = aws_iam_instance_profile.test_instance[0].name
  associate_public_ip_address = false

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  root_block_device {
    encrypted = true
  }

  tags = { Name = "${var.project}-network-test" }

  lifecycle {
    precondition {
      condition     = var.nat_mode != "none" || var.enable_interface_endpoints && alltrue([for s in ["ssm", "ssmmessages", "ec2messages"] : contains(var.interface_endpoint_services, s)])
      error_message = "The test instance needs a path to SSM: a NAT Gateway, or interface endpoints for ssm, ssmmessages and ec2messages."
    }
  }

  depends_on = [aws_route.app_nat]
}
