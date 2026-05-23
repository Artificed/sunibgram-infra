module "vpc" {
  source = "../../modules/vpc"

  project    = var.project
  env        = "prod"
  cidr_block = "10.0.0.0/16"
  azs        = ["ap-southeast-3a", "ap-southeast-3b"]

  public_subnet_cidrs  = ["10.0.0.0/20", "10.0.16.0/20"]
  private_subnet_cidrs = ["10.0.128.0/20", "10.0.144.0/20"]

  enable_nat_gateway = false
}

module "ec2_app" {
  source = "../../modules/ec2-app"

  project       = var.project
  env           = "prod"
  vpc_id        = module.vpc.vpc_id
  subnet_id     = module.vpc.public_subnet_ids[0]
  instance_type = var.app_instance_type
}

module "ecr" {
  source = "../../modules/ecr"

  project      = var.project
  env          = "prod"
  repositories = ["backend", "frontend"]
}

data "aws_iam_policy_document" "ec2_ecr_pull" {
  statement {
    actions = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    actions = [
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchCheckLayerAvailability",
    ]
    resources = [for r in module.ecr.repositories : r.arn]
  }
}

resource "aws_iam_role_policy" "ec2_ecr_pull" {
  name   = "${var.project}-prod-ecr-pull"
  role   = module.ec2_app.iam_role_name
  policy = data.aws_iam_policy_document.ec2_ecr_pull.json
}
