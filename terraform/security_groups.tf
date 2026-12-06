# =============================================================
# セキュリティグループ（AWS のファイアウォール。サーバーの入り口の見張り番）
# EC2 に入ってよいのは、自分の家のネット（my_ip）から、次の3つのポートだけ。
#   22   … SSH（サーバーに入って作業する）
#   80   … 画面（Nginx が受ける。講義動画と同じ形）
#   8080 … アプリ（Spring Boot の API）
# =============================================================

resource "aws_security_group" "ec2" {
  name        = "${var.project_name}-ec2-sg"
  description = "EC2: SSH and app, from my IP only"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${var.project_name}-ec2-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.ec2.id
  description       = "SSH from my IP"
  cidr_ipv4         = "${var.my_ip}/32"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.ec2.id
  description       = "HTTP (Nginx) from my IP"
  cidr_ipv4         = "${var.my_ip}/32"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "app" {
  security_group_id = aws_security_group.ec2.id
  description       = "App (Spring Boot API) from my IP"
  cidr_ipv4         = "${var.my_ip}/32"
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
}

# サーバーから外へ出る通信（Java などをダウンロードするため）は、すべて許す
resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.ec2.id
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# =============================================================
# RDS のセキュリティグループ（段階2）
# 5432 番（PostgreSQL）を、EC2 のセキュリティグループを持つサーバーからだけ通す。
# 住所ではなく「EC2 の名札（セキュリティグループ）」で許すので、EC2 の住所が変わっても直さなくてよい。
# 自分の家のパソコンからも、直接は入れない。
# =============================================================

resource "aws_security_group" "rds" {
  name        = "${var.project_name}-rds-sg"
  description = "RDS: PostgreSQL from EC2 only"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${var.project_name}-rds-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_ec2" {
  security_group_id            = aws_security_group.rds.id
  description                  = "PostgreSQL from EC2"
  referenced_security_group_id = aws_security_group.ec2.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}
