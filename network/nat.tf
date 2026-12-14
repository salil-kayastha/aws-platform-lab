# NAT Gateways are the most expensive thing in this stack (~US$0.06/hour each in
# Sydney plus a per-GB processing fee), so var.nat_mode decides how many exist.

locals {
  nat_azs = {
    none   = []
    single = [local.azs[0]]
    per_az = local.azs
  }[var.nat_mode]
}

resource "aws_eip" "nat" {
  for_each = toset(local.nat_azs)

  domain = "vpc"
  tags   = { Name = "${var.project}-nat-${each.key}" }

  depends_on = [aws_internet_gateway.main]
}

resource "aws_nat_gateway" "main" {
  for_each = toset(local.nat_azs)

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.public[each.key].id
  tags          = { Name = "${var.project}-${each.key}" }

  depends_on = [aws_internet_gateway.main]
}

# Each app route table points at the NAT in its own AZ (per_az) or the only one (single).
resource "aws_route" "app_nat" {
  for_each = var.nat_mode == "none" ? toset([]) : toset(local.azs)

  route_table_id         = aws_route_table.app[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main[var.nat_mode == "per_az" ? each.key : local.azs[0]].id
}
