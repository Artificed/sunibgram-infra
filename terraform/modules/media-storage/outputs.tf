output "buckets" {
  value = { for k, b in aws_s3_bucket.this : k => {
    id  = b.id
    arn = b.arn
  } }
}

output "cloudfront_domain" {
  value = aws_cloudfront_distribution.media.domain_name
}

output "cloudfront_distribution_id" {
  value = aws_cloudfront_distribution.media.id
}

output "cloudfront_distribution_arn" {
  value = aws_cloudfront_distribution.media.arn
}
