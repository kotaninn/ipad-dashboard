variable "region" {
  description = "S3バケットを作るリージョン"
  type        = string
  default     = "ap-northeast-1" # 東京
}

variable "bucket_name" {
  description = "S3バケット名（世界で一意にする必要がある）"
  type        = string
  default     = "kotaninn-ipad-dashboard"
}
