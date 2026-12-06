# =============================================================
# 変えられる値（変数）
# 値そのものは terraform.tfvars に書く（Git に入れない。見本は terraform.tfvars.example）
# =============================================================

variable "region" {
  description = "AWS の地域。プロジェクト「Idea Incubator」はシドニー（ap-southeast-2）でしか使えない"
  type        = string
  default     = "ap-southeast-2"
}

variable "project_name" {
  description = "作るものの名前の頭に付ける文字"
  type        = string
  default     = "taskapp"
}

variable "instance_type" {
  description = "EC2 サーバーの大きさ。無料プランで使えるもの（aws ec2 describe-instance-types で確かめた）"
  type        = string
  default     = "t3.micro"
}

variable "my_ip" {
  description = "アクセスを許す、自分の家のネットの住所（グローバル IP）。例：203.0.113.10。住所が変わったら書き換えて terraform apply し直す"
  type        = string

  validation {
    condition     = can(cidrhost("${var.my_ip}/32", 0))
    error_message = "my_ip には、203.0.113.10 のような IPv4 の住所を1つだけ書いてください（/32 は付けない）。"
  }
}

variable "public_key_path" {
  description = "SSH の公開の鍵のファイル（秘密の鍵ではない）。パソコンの中の場所"
  type        = string
  default     = "~/.ssh/taskapp-aws.pub"
}
