# Internet Gateway
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    "Name" = "n8n-${var.environment_tag}-igw-apne1"
  }
}
