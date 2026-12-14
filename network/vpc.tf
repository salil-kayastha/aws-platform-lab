# Three-tier VPC across var.az_count AZs:
#   public  - ALB and NAT Gateways; the only tier with a route to the Internet Gateway
#   app     - ECS tasks, Lambda ENIs, EKS nodes; egress via NAT (or endpoints only)
#   data    - RDS; no route to the internet at all

data "aws_availability_zones" "available" {
  state = "available"

  # Skip Local Zones / Wavelength zones, which need opt-in and lack many services.
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, var.az_count)

  # AZ name => index, so subnets are keyed by AZ (stable) but CIDRs use the index.
  az_index = { for i, az in local.azs : az => i }

  # CIDR plan for a /16 (ADR 0003). With 10.20.0.0/16:
  #   public  /24 per AZ  10.20.0.0/24,   10.20.1.0/24,   10.20.2.0/24
  #   app     /20 per AZ  10.20.16.0/20,  10.20.32.0/20,  10.20.48.0/20
  #   data    /24 per AZ  10.20.240.0/24, 10.20.241.0/24, 10.20.242.0/24
  # App subnets are big because every Fargate task and EKS pod takes an IP.
  public_cidrs = { for az, i in local.az_index : az => cidrsubnet(var.vpc_cidr, 8, i) }
  app_cidrs    = { for az, i in local.az_index : az => cidrsubnet(var.vpc_cidr, 4, i + 1) }
  data_cidrs   = { for az, i in local.az_index : az => cidrsubnet(var.vpc_cidr, 8, 240 + i) }
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true # needed for interface endpoints' private DNS

  tags = { Name = var.project }
}

# Strip every rule from the default security group so nothing can use it by accident
# (CIS AWS Foundations 5.4). Real workloads get their own groups.
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.project}-default-DO-NOT-USE" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = var.project }
}

# --- Subnets -------------------------------------------------------------------

resource "aws_subnet" "public" {
  for_each = local.public_cidrs

  vpc_id            = aws_vpc.main.id
  availability_zone = each.key
  cidr_block        = each.value

  # Nothing here needs an auto-assigned public IP: the ALB and NAT get their own.
  map_public_ip_on_launch = false

  tags = {
    Name                     = "${var.project}-public-${each.key}"
    Tier                     = "public"
    "kubernetes.io/role/elb" = "1" # internet-facing load balancers (Phase 7)
  }
}

resource "aws_subnet" "app" {
  for_each = local.app_cidrs

  vpc_id            = aws_vpc.main.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = {
    Name                              = "${var.project}-app-${each.key}"
    Tier                              = "app"
    "kubernetes.io/role/internal-elb" = "1" # internal load balancers (Phase 7)
  }
}

resource "aws_subnet" "data" {
  for_each = local.data_cidrs

  vpc_id            = aws_vpc.main.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = {
    Name = "${var.project}-data-${each.key}"
    Tier = "data"
  }
}

# --- Route tables --------------------------------------------------------------

# Public: one table, default route to the Internet Gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.project}-public" }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# App: one table per AZ, so per_az NAT can keep traffic inside its own AZ.
resource "aws_route_table" "app" {
  for_each = local.az_index
  vpc_id   = aws_vpc.main.id
  tags     = { Name = "${var.project}-app-${each.key}" }
}

resource "aws_route_table_association" "app" {
  for_each       = aws_subnet.app
  subnet_id      = each.value.id
  route_table_id = aws_route_table.app[each.key].id
}

# Data: one table, local route only. RDS never initiates connections to the internet.
resource "aws_route_table" "data" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.project}-data" }
}

resource "aws_route_table_association" "data" {
  for_each       = aws_subnet.data
  subnet_id      = each.value.id
  route_table_id = aws_route_table.data.id
}
