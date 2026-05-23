output "repositories" {
  value = { for k, r in aws_ecr_repository.this : k => {
    name           = r.name
    arn            = r.arn
    repository_url = r.repository_url
  } }
}
