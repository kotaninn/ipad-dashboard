output "url" {
  description = "iPadで開くURL"
  value       = "https://${aws_cloudfront_distribution.site.domain_name}"
}

output "bucket_name" {
  value = aws_s3_bucket.site.id
}

output "distribution_id" {
  description = "キャッシュ削除（Invalidation）やGitHub Actionsで使うID"
  value       = aws_cloudfront_distribution.site.id
}
