locals {
  secret_name   = "prod/orders-api/db"
  sm_endpoint   = "secretsmanager.${var.region}.amazonaws.com"
  irsa_subject  = "system:serviceaccount:orders:orders-db-reader"
  github_issuer = "token.actions.githubusercontent.com"
  rotation_name = "orders-api-postgres-alternating"
}

resource "aws_kms_key" "orders" {
  description             = "Encrypt the orders-api production database credential"
  enable_key_rotation     = true
  deletion_window_in_days = 30

  # Account delegation permits scoped identity policies. It grants no workload access on its own.
  # Key administration is separately controlled by IAM in the platform account.
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "EnableAccountIAMDelegation"
      Effect    = "Allow"
      Principal = { AWS = "arn:aws:iam::${var.account_id}:root" }
      Action    = "kms:*"
      Resource  = "*"
    }]
  })
}

resource "aws_secretsmanager_secret" "orders_db" {
  name                    = local.secret_name
  kms_key_id              = aws_kms_key.orders.arn
  recovery_window_in_days = 30
}

resource "aws_iam_role" "eso_reader" {
  name = "orders-db-reader"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = "arn:aws:iam::${var.account_id}:oidc-provider/${var.eks_oidc_issuer}" }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${var.eks_oidc_issuer}:aud" = "sts.amazonaws.com"
          "${var.eks_oidc_issuer}:sub" = local.irsa_subject
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "eso_reader" {
  role = aws_iam_role.eso_reader.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "secretsmanager:GetSecretValue"
        Resource = aws_secretsmanager_secret.orders_db.arn
        Condition = {
          StringEqualsIfExists = { "secretsmanager:VersionStage" = "AWSCURRENT" }
          Null                 = { "secretsmanager:VersionId" = "true" }
        }
      },
      {
        Effect   = "Allow"
        Action   = "kms:Decrypt"
        Resource = aws_kms_key.orders.arn
        Condition = {
          StringEquals = {
            "kms:ViaService"                  = local.sm_endpoint
            "kms:EncryptionContext:SecretARN" = aws_secretsmanager_secret.orders_db.arn
          }
        }
      }
    ]
  })
}

resource "aws_iam_role" "gha_publish" {
  name                 = "orders-api-oidc-publish"
  max_session_duration = 3600
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = "arn:aws:iam::${var.account_id}:oidc-provider/${local.github_issuer}" }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${local.github_issuer}:aud" = "sts.amazonaws.com"
          "${local.github_issuer}:sub" = "repo:${var.github_repo}:environment:orders-image-publish"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "gha_publish" {
  role = aws_iam_role.gha_publish.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchGetImage", "ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart", "ecr:CompleteLayerUpload", "ecr:PutImage"
        ]
        Resource = "arn:aws:ecr:${var.region}:${var.account_id}:repository/${var.ecr_repository_name}"
      }
    ]
  })
}
