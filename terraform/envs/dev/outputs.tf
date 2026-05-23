output "bucket_names" {
  value = { for k, b in module.media_storage.buckets : k => b.id }
}

output "bucket_region" {
  value = var.region
}

output "cloudfront_domain" {
  value = module.media_storage.cloudfront_domain
}

output "cloudfront_distribution_id" {
  value = module.media_storage.cloudfront_distribution_id
}

output "backend_access_key_id" {
  value = aws_iam_access_key.backend.id
}

output "backend_secret_access_key" {
  value     = aws_iam_access_key.backend.secret
  sensitive = true
}
