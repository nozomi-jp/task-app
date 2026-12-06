# =============================================================
# Terraform と AWS の基本の設定
# 認証は aws login（期限つきの認証情報）を使う。アクセスキーはここに書かない。
# =============================================================

terraform {
  required_version = ">= 1.14"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    # RDS のパスワードを作る部品（段階2）
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = var.region

  # 作ったものすべてに付ける名札（AWS の画面で、このアプリのものだとわかるように）
  default_tags {
    tags = {
      Project   = var.project_name
      ManagedBy = "terraform"
    }
  }
}
