output "bucket_names" {
  value = { for k, b in aws_s3_bucket.this : k => b.id }
}

output "bucket_region" {
  value = var.region
}

output "cloudfront_domain" {
  value = aws_cloudfront_distribution.media.domain_name
}

output "cloudfront_distribution_id" {
  value = aws_cloudfront_distribution.media.id
}

output "backend_access_key_id" {
  value = aws_iam_access_key.backend_dev.id
}

output "backend_secret_access_key" {
  value     = aws_iam_access_key.backend_dev.secret
  sensitive = true
}
