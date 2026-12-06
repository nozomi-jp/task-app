# =============================================================
# 作ったあとに表示する値
# =============================================================

output "ec2_public_ip" {
  description = "EC2 サーバーの、外から見える住所"
  value       = aws_instance.app.public_ip
}

output "ssh_command" {
  description = "サーバーに入るコマンド（PowerShell で打つ）"
  value       = "ssh -i ~/.ssh/taskapp-aws ec2-user@${aws_instance.app.public_ip}"
}

output "web_url" {
  description = "画面の URL（Nginx、ポート 80）。段階1では Nginx の初期画面が出る"
  value       = "http://${aws_instance.app.public_ip}"
}

output "db_endpoint" {
  description = "RDS の住所（VPC の中からだけ使える）"
  value       = aws_db_instance.main.address
}

output "db_password" {
  description = "RDS のパスワード。terraform output -raw db_password で見る（画面に出さない）"
  value       = random_password.db.result
  sensitive   = true
}

output "api_url" {
  description = "Spring Boot の URL（ポート 8080）。段階3でアプリを置いたあとに使える"
  value       = "http://${aws_instance.app.public_ip}:8080"
}
