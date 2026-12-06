# =============================================================
# EC2 サーバー1台
# Amazon Linux 2023（AWS が用意している Linux）に、Java 25（Amazon Corretto 25）と Nginx を入れる。
# Java は要件定義書 13.4 の版（Java 25）に合わせる。パソコンは Eclipse Temurin 25 だが、どちらも同じ Java 25。
# Nginx は、画面（ポート 80）を受ける Web サーバー（講義動画と同じ形）。
# 画面のビルドはパソコンで行うので、Node.js は入れない（段階3で、どう置くかを決める）。
# =============================================================

# 最新の Amazon Linux 2023（x86_64）の番号を、AWS に聞く
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# SSH の鍵。公開の鍵だけを AWS に渡す（秘密の鍵はパソコンから出さない）
resource "aws_key_pair" "main" {
  key_name   = "${var.project_name}-key"
  public_key = file(pathexpand(var.public_key_path))
}

resource "aws_instance" "app" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public[0].id
  vpc_security_group_ids = [aws_security_group.ec2.id]
  key_name               = aws_key_pair.main.key_name

  # サーバーの情報を読むときに、合言葉（トークン）を必須にする（安全のための、AWS のおすすめ設定）
  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }

  # 最初に起動したときに1回だけ動く準備の命令（ユーザーデータ）
  user_data = <<-EOF
    #!/bin/bash
    set -eux
    dnf install -y java-25-amazon-corretto-headless nginx
    java -version
    systemctl enable --now nginx
  EOF

  tags = { Name = "${var.project_name}-ec2" }
}
