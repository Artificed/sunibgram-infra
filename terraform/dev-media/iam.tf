resource "aws_iam_user" "backend_dev" {
  name = "sunibgram-backend-dev"
}

data "aws_iam_policy_document" "backend_dev" {
  statement {
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [for b in aws_s3_bucket.this : b.arn]
  }

  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = [for b in aws_s3_bucket.this : "${b.arn}/*"]
  }
}

resource "aws_iam_user_policy" "backend_dev" {
  name   = "sunibgram-media-dev-access"
  user   = aws_iam_user.backend_dev.name
  policy = data.aws_iam_policy_document.backend_dev.json
}

resource "aws_iam_access_key" "backend_dev" {
  user = aws_iam_user.backend_dev.name
}
