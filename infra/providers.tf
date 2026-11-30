terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.region

  # 作成するすべてのリソースに付けるタグ（コスト確認や整理に使う）
  default_tags {
    tags = {
      Project   = "ipad-dashboard"
      ManagedBy = "terraform"
    }
  }
}
