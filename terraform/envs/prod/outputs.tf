output "vpc_id" {
  value = module.vpc.vpc_id
}

output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.vpc.private_subnet_ids
}

output "app_instance_id" {
  value = module.ec2_app.instance_id
}

output "app_public_ip" {
  value = module.ec2_app.public_ip
}

output "ecr_repositories" {
  value = { for k, r in module.ecr.repositories : k => r.repository_url }
}

output "db_address" {
  value = module.rds.address
}

output "db_port" {
  value = module.rds.port
}

output "db_name" {
  value = module.rds.db_name
}

output "db_username" {
  value = module.rds.username
}

output "db_password" {
  value     = module.rds.password
  sensitive = true
}

output "media_bucket_names" {
  value = { for k, b in module.media_storage.buckets : k => b.id }
}

output "cloudfront_domain" {
  value = module.media_storage.cloudfront_domain
}

output "gha_deployer_role_arn" {
  value = module.github_oidc.role_arn
}
