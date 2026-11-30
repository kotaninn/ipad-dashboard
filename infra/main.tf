# ============================================================
# S3：index.html を置く非公開バケット
# ============================================================
resource "aws_s3_bucket" "site" {
  bucket = var.bucket_name
}

# パブリックアクセスはすべてブロック（CloudFront経由でしか読めないようにする）
resource "aws_s3_bucket_public_access_block" "site" {
  bucket                  = aws_s3_bucket.site.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# index.html をアップロード
# 中身が変わると etag（ハッシュ値）が変わり、apply で再アップロードされる
resource "aws_s3_object" "index" {
  bucket        = aws_s3_bucket.site.id
  key           = "index.html"
  source        = "${path.module}/../index.html"
  etag          = filemd5("${path.module}/../index.html")
  content_type  = "text/html; charset=utf-8"
  cache_control = "max-age=300" # CloudFrontのキャッシュを5分にして、更新が早く反映されるようにする
}

# ============================================================
# CloudFront：HTTPSで配信する
# ============================================================

# OAC：CloudFrontがS3にアクセスするときにリクエストへ署名する
resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "${var.bucket_name}-oac"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# AWSが用意しているキャッシュポリシー「CachingOptimized」
data "aws_cloudfront_cache_policy" "optimized" {
  name = "Managed-CachingOptimized"
}

resource "aws_cloudfront_distribution" "site" {
  enabled             = true
  comment             = "iPad dashboard"
  default_root_object = "index.html"
  price_class         = "PriceClass_200" # 日本を含む地域のエッジだけを使い、料金を抑える

  origin {
    origin_id                = "s3-site"
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  default_cache_behavior {
    target_origin_id       = "s3-site"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = data.aws_cloudfront_cache_policy.optimized.id
    compress               = true
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

# ============================================================
# バケットポリシー：このCloudFrontからの読み取りだけを許可する
# ============================================================
data "aws_iam_policy_document" "site" {
  statement {
    sid       = "AllowCloudFrontOAC"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.site.arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.site.arn]
    }
  }
}

resource "aws_s3_bucket_policy" "site" {
  bucket = aws_s3_bucket.site.id
  policy = data.aws_iam_policy_document.site.json

  # パブリックアクセスブロックの設定が終わってからポリシーを付ける
  depends_on = [aws_s3_bucket_public_access_block.site]
}
