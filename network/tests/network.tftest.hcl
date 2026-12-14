# Plan-only tests with a mocked AWS provider: no credentials, no cost.
#   terraform -chdir=network init -backend=false && terraform -chdir=network test

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["ap-southeast-2a", "ap-southeast-2b", "ap-southeast-2c"]
    }
  }

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  # IAM policy documents must render as valid JSON for the roles that use them.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

run "cidr_plan_two_azs" {
  command = plan

  assert {
    condition     = join(",", local.azs) == "ap-southeast-2a,ap-southeast-2b"
    error_message = "Expected the first two AZs."
  }

  assert {
    condition = (
      aws_subnet.public["ap-southeast-2a"].cidr_block == "10.20.0.0/24" &&
      aws_subnet.public["ap-southeast-2b"].cidr_block == "10.20.1.0/24" &&
      aws_subnet.app["ap-southeast-2a"].cidr_block == "10.20.16.0/20" &&
      aws_subnet.app["ap-southeast-2b"].cidr_block == "10.20.32.0/20" &&
      aws_subnet.data["ap-southeast-2a"].cidr_block == "10.20.240.0/24" &&
      aws_subnet.data["ap-southeast-2b"].cidr_block == "10.20.241.0/24"
    )
    error_message = "Subnet CIDRs don't match the plan in ADR 0003."
  }

  assert {
    condition     = length(aws_nat_gateway.main) == 1 && length(aws_route.app_nat) == 2
    error_message = "single mode: one NAT, both app route tables pointing at it."
  }

  assert {
    condition     = length(aws_vpc_endpoint.interface) == 0 && length(aws_instance.test) == 0
    error_message = "Paid extras must be off by default."
  }
}

run "three_azs_per_az_nat" {
  command = plan

  variables {
    az_count = 3
    nat_mode = "per_az"
  }

  assert {
    condition     = length(aws_nat_gateway.main) == 3 && length(aws_route.app_nat) == 3
    error_message = "per_az mode: one NAT and one default route per AZ."
  }

  assert {
    condition     = aws_subnet.app["ap-southeast-2c"].cidr_block == "10.20.48.0/20"
    error_message = "Third app subnet should be 10.20.48.0/20."
  }
}

run "no_nat" {
  command = plan

  variables {
    nat_mode                   = "none"
    enable_interface_endpoints = true
  }

  assert {
    condition     = length(aws_nat_gateway.main) == 0 && length(aws_eip.nat) == 0 && length(aws_route.app_nat) == 0
    error_message = "none mode: no NAT, no EIPs, no default route in app tables."
  }

  assert {
    condition     = length(aws_vpc_endpoint.interface) == 5
    error_message = "Expected the five default interface endpoints."
  }
}

run "test_instance_needs_a_path_to_ssm" {
  command = plan

  variables {
    nat_mode             = "none"
    enable_test_instance = true
  }

  override_data {
    target = data.aws_ssm_parameter.al2023_arm64[0]
    values = { insecure_value = "ami-0123456789abcdef0" }
  }

  expect_failures = [aws_instance.test]
}

run "rejects_non_slash_16" {
  command = plan

  variables {
    vpc_cidr = "10.20.0.0/20"
  }

  expect_failures = [var.vpc_cidr]
}
