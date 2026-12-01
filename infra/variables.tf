variable "region" {
  description = "S3バケットを作るリージョン"
  type        = string
  default     = "ap-southeast-2" # シドニー（大学アカウントのリージョン制限のため）
}

variable "bucket_name" {
  description = "S3バケット名（世界で一意にする必要がある）"
  type        = string
  default     = "kotaninn-ipad-dashboard"
}
