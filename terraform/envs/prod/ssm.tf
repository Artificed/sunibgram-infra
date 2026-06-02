locals {
  ssm_prefix = "/${var.project}/prod"

  backend_managed = {
    "PORT" = { type = "String", value = "8080" }

    "DB_HOST"     = { type = "String", value = module.rds.address }
    "DB_PORT"     = { type = "String", value = tostring(module.rds.port) }
    "DB_USER"     = { type = "String", value = module.rds.username }
    "DB_NAME"     = { type = "String", value = module.rds.db_name }
    "DB_SSLMODE"  = { type = "String", value = "require" }
    "DB_PASSWORD" = { type = "SecureString", value = module.rds.password }

    "JWT_ACCESS_TOKEN_DURATION" = { type = "String", value = "1h" }
    "JWT_SESSION_DURATION"      = { type = "String", value = "2160h" }

    "S3_REGION"         = { type = "String", value = var.region }
    "S3_CDN_BASE_URL"   = { type = "String", value = "https://${module.media_storage.cloudfront_domain}" }
    "S3_BUCKET_MEDIA"   = { type = "String", value = module.media_storage.buckets["media"].id }
    "S3_BUCKET_PRIVATE" = { type = "String", value = module.media_storage.buckets["private"].id }

    "TRUSTED_PROXIES"    = { type = "String", value = "172.16.0.0/12,127.0.0.1,::1" }
    "CORS_ALLOW_ORIGINS" = { type = "String", value = "https://sunibgram.com" }

    "REDIS_ADDR" = { type = "String", value = "redis:6379" }

    "MIDTRANS_ENV" = { type = "String", value = "production" }
    "OPENAI_MODEL" = { type = "String", value = "gpt-5-nano" }

    "SMTP_HOST" = { type = "String", value = "smtp.gmail.com" }
    "SMTP_PORT" = { type = "String", value = "587" }
  }

  frontend_managed = {
    "NEXT_PUBLIC_API_URL"    = { type = "String", value = "https://sunibgram.com" }
    "NEXT_PUBLIC_SOCKET_URL" = { type = "String", value = "https://sunibgram.com" }
    "API_URL"                = { type = "String", value = "http://backend:8080" }
  }

  backend_unmanaged = {
    "JWT_SECRET"      = "SecureString"
    "CHAT_MASTER_KEY" = "SecureString"
    "OTP_HMAC_SECRET" = "SecureString"

    "ADMIN_EMAIL"    = "String"
    "ADMIN_PASSWORD" = "SecureString"
    "ADMIN_NAME"     = "String"
    "ADMIN_USERNAME" = "String"

    "AGENT_EMAIL"    = "String"
    "AGENT_PASSWORD" = "SecureString"
    "AGENT_NAME"     = "String"
    "AGENT_USERNAME" = "String"

    "SMTP_USERNAME" = "String"
    "SMTP_PASSWORD" = "SecureString"

    "MIDTRANS_MERCHANT_ID" = "String"
    "MIDTRANS_CLIENT_KEY"  = "String"
    "MIDTRANS_SERVER_KEY"  = "SecureString"

    "OPENAI_API_KEY" = "SecureString"

    "FRONTEND_BASE_URL" = "String"
    "DEEPSEEK_API_KEY"  = "SecureString"
    "DEEPSEEK_BASE_URL" = "String"
    "DEEPSEEK_MODEL"    = "String"
  }

  frontend_unmanaged = {
    "NEXT_PUBLIC_KLIPY_API_KEY" = "String"
  }
}

resource "aws_ssm_parameter" "backend_managed" {
  for_each = local.backend_managed

  name  = "${local.ssm_prefix}/backend/${each.key}"
  type  = each.value.type
  value = each.value.value
}

resource "aws_ssm_parameter" "backend_unmanaged" {
  for_each = local.backend_unmanaged

  name  = "${local.ssm_prefix}/backend/${each.key}"
  type  = each.value
  value = "TBD"

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "frontend_managed" {
  for_each = local.frontend_managed

  name  = "${local.ssm_prefix}/frontend/${each.key}"
  type  = each.value.type
  value = each.value.value
}

resource "aws_ssm_parameter" "frontend_unmanaged" {
  for_each = local.frontend_unmanaged

  name  = "${local.ssm_prefix}/frontend/${each.key}"
  type  = each.value
  value = "TBD"

  lifecycle {
    ignore_changes = [value]
  }
}

data "aws_iam_policy_document" "ec2_ssm_read" {
  statement {
    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
      "ssm:GetParametersByPath",
    ]
    resources = ["arn:aws:ssm:${var.region}:*:parameter${local.ssm_prefix}/*"]
  }

  statement {
    actions   = ["kms:Decrypt"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["ssm.${var.region}.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "ec2_ssm_read" {
  name   = "${var.project}-prod-ssm-read"
  role   = module.ec2_app.iam_role_name
  policy = data.aws_iam_policy_document.ec2_ssm_read.json
}
