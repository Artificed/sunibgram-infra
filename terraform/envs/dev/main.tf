module "media_storage" {
  source = "../../modules/media-storage"

  project = var.project
  env     = "dev"
}

resource "aws_iam_user" "backend" {
  name = "${var.project}-backend-dev"
}

data "aws_iam_policy_document" "backend" {
  statement {
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [for b in module.media_storage.buckets : b.arn]
  }

  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = [for b in module.media_storage.buckets : "${b.arn}/*"]
  }
}

resource "aws_iam_user_policy" "backend" {
  name   = "${var.project}-media-dev-access"
  user   = aws_iam_user.backend.name
  policy = data.aws_iam_policy_document.backend.json
}

resource "aws_iam_access_key" "backend" {
  user = aws_iam_user.backend.name
}
