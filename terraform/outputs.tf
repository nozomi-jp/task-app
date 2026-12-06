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
  description = "アプリの URL（Nginx、ポート 80）。deploy/deploy.ps1 でデプロイしたあとに開ける"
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
