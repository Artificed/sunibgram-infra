module "github_oidc" {
  source = "../../modules/github-oidc"

  project     = var.project
  env         = "prod"
  github_repo = "fortino22/sunibgram"

  ecr_repository_arns = [for r in module.ecr.repositories : r.arn]
  ec2_instance_arn    = module.ec2_app.instance_arn
}
