resource "aws_vpc" "vpc" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  tags = merge(var.tags, {
    Name = "${var.name}-vpc"
  })
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.vpc.id

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  tags = merge(var.tags, {
    Name = "${var.name}-igw"
  })
}

resource "aws_eip" "eip" {
  domain = "vpc"

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.eip.id
  subnet_id     = aws_subnet.public[0].id
  depends_on    = [aws_internet_gateway.igw]

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  tags = merge(var.tags, {
    Name = "${var.name}-nat"
  })
}

resource "aws_subnet" "public" {
  count = length(var.public_subnets)

  vpc_id                  = aws_vpc.vpc.id
  cidr_block              = var.public_subnets[count.index]
  availability_zone       = var.azs[count.index]
  map_public_ip_on_launch = true

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  tags = merge(var.tags, {
    Name = "${var.name}-public-${var.azs[count.index]}"
    "kubernetes.io/role/elb" = 1
  })
}

resource "aws_subnet" "private" {
  count = length(var.private_subnets)

  vpc_id            = aws_vpc.vpc.id
  cidr_block        = var.private_subnets[count.index]
  availability_zone = var.azs[count.index]

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  tags = merge(var.tags, {
    Name = "${var.name}-private-${var.azs[count.index]}"
    "kubernetes.io/role/internal-elb" = 1
  })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  tags = merge(var.tags, {
    Name = "${var.name}-public-rt"
  })
}

resource "aws_route_table_association" "public" {
  count = length(aws_subnet.public)

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.vpc.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  tags = merge(var.tags, {
    Name = "${var.name}-private-rt"
  })
}

resource "aws_route_table_association" "private" {
  count = length(aws_subnet.private)

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}
