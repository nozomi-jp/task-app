# =============================================================
# RDS（データベース専用のサービス）：PostgreSQL 18.7
# 要件定義書 13.4 の版（Docker の PostgreSQL 18.7）に合わせる。
# 外からの住所は付けず（publicly_accessible = false）、EC2 からだけつながるようにする。
# =============================================================

# データベースのパスワードを、Terraform が作る（記号は、接続の文字で困らないものだけにする）。
# パスワードは tfstate（Git に入れない記録）にだけ残る。見るときは terraform output -raw db_password
resource "random_password" "db" {
  length           = 24
  special          = true
  override_special = "-_"
}

# RDS を置く区画のまとまり。RDS は、ちがう場所（AZ）の区画を2つ以上必要とする
resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-db-subnets"
  subnet_ids = aws_subnet.public[*].id

  tags = { Name = "${var.project_name}-db-subnets" }
}

resource "aws_db_instance" "main" {
  identifier     = "${var.project_name}-db"
  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  db_name  = "taskboard"
  username = "taskboard"
  password = random_password.db.result

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false
  multi_az               = false

  # 練習用なので、自動バックアップはとらず、消すときの最後のバックアップ（スナップショット）も作らない
  backup_retention_period = 0
  skip_final_snapshot     = true
  deletion_protection     = false
  apply_immediately       = true

  tags = { Name = "${var.project_name}-db" }
}
