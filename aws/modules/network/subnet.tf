# subnet.tf

# Public Subnets (ALB requires minimum 2 AZs)
resource "aws_subnet" "public" {
  count                   = length(var.availability_zones)
  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 4, count.index)
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "n8n-${var.environment_tag}-subnet-${var.availability_zones[count.index]}-apne1-public"
  }
}

