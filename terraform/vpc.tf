# =============================================================
# ネットワーク（VPC）
# AWS の中に作る、自分専用のネットワーク。家の中の LAN のようなもの。
# 公開サブネット（インターネットとつながる部屋）を2つ作る。
# 2つにするのは、段階2の RDS（データベース）が、ちがう場所（AZ）に2つ以上のサブネットを必要とするため。
# NAT ゲートウェイ（月に数千円かかる）は使わない。VPC・サブネット・インターネットゲートウェイは無料。
# =============================================================

# この地域で使える場所（アベイラビリティゾーン。データセンターのまとまり）
data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "${var.project_name}-vpc" }
}

# インターネットとの出入り口
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "${var.project_name}-igw" }
}

# 公開サブネット（2つの場所に1つずつ）。ここに置いたサーバーには、外から見える住所（パブリック IP）が付く
resource "aws_subnet" "public" {
  count = 2

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(aws_vpc.main.cidr_block, 8, count.index)
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = { Name = "${var.project_name}-public-${count.index + 1}" }
}

# 公開サブネットの道案内：インターネット行き（0.0.0.0/0）は出入り口へ
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "${var.project_name}-public-rt" }
}

resource "aws_route_table_association" "public" {
  count = 2

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}
