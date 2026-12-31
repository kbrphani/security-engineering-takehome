resource "aws_cloudwatch_log_group" "rotation" {
  name              = "/aws/lambda/${local.rotation_name}"
  retention_in_days = 90
}

resource "aws_iam_role" "rotation" {
  name = "orders-postgres-rotation"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "rotation" {
  role = aws_iam_role.rotation.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat([
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:DescribeSecret", "secretsmanager:GetSecretValue",
          "secretsmanager:PutSecretValue", "secretsmanager:UpdateSecretVersionStage"
        ]
        Resource = aws_secretsmanager_secret.orders_db.arn
      },
      {
        Effect   = "Allow"
        Action   = "secretsmanager:GetSecretValue"
        Resource = var.database_rotation_admin_secret_arn
      },
      {
        Effect   = "Allow"
        Action   = "secretsmanager:GetRandomPassword"
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:GenerateDataKey"]
        Resource = aws_kms_key.orders.arn
        Condition = {
          StringEquals = {
            "kms:ViaService"                  = local.sm_endpoint
            "kms:EncryptionContext:SecretARN" = aws_secretsmanager_secret.orders_db.arn
          }
        }
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "arn:aws:logs:${var.region}:${var.account_id}:log-group:${aws_cloudwatch_log_group.rotation.name}:*"
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface", "ec2:DescribeNetworkInterfaces", "ec2:DescribeSubnets",
          "ec2:DeleteNetworkInterface", "ec2:AssignPrivateIpAddresses", "ec2:UnassignPrivateIpAddresses"
        ]
        Resource = "*"
      },
      {
        Sid    = "DisallowEniOperationsFromFunctionCode"
        Effect = "Deny"
        Action = [
          "ec2:CreateNetworkInterface", "ec2:DescribeNetworkInterfaces", "ec2:DescribeSubnets",
          "ec2:DeleteNetworkInterface", "ec2:AssignPrivateIpAddresses", "ec2:UnassignPrivateIpAddresses"
        ]
        Resource = "*"
        Condition = {
          ArnEquals = { "lambda:SourceFunctionArn" = "arn:aws:lambda:${var.region}:${var.account_id}:function:${local.rotation_name}" }
        }
      }
      ], var.database_rotation_admin_kms_key_arn == null ? [] : [
      {
        Effect   = "Allow"
        Action   = "kms:Decrypt"
        Resource = var.database_rotation_admin_kms_key_arn
        Condition = {
          StringEquals = {
            "kms:ViaService"                  = local.sm_endpoint
            "kms:EncryptionContext:SecretARN" = var.database_rotation_admin_secret_arn
          }
        }
      }
    ])
  })
}

resource "aws_lambda_function" "rotation" {
  function_name     = local.rotation_name
  role              = aws_iam_role.rotation.arn
  handler           = "lambda_function.lambda_handler"
  runtime           = "python3.12"
  architectures     = ["x86_64"]
  timeout           = 60
  s3_bucket         = var.rotation_artifact_bucket
  s3_key            = var.rotation_artifact_key
  s3_object_version = var.rotation_artifact_version
  source_code_hash  = var.rotation_artifact_sha256

  environment {
    variables = {
      SECRETS_MANAGER_ENDPOINT = "https://${local.sm_endpoint}"
    }
  }

  vpc_config {
    subnet_ids         = var.rotation_subnet_ids
    security_group_ids = [var.rotation_security_group_id]
  }

  depends_on = [aws_iam_role_policy.rotation, aws_cloudwatch_log_group.rotation]
}

resource "aws_lambda_permission" "secrets_manager" {
  statement_id   = "AllowOrdersSecretRotation"
  action         = "lambda:InvokeFunction"
  function_name  = aws_lambda_function.rotation.function_name
  principal      = "secretsmanager.amazonaws.com"
  source_account = var.account_id
  source_arn     = aws_secretsmanager_secret.orders_db.arn
}

resource "aws_secretsmanager_secret_rotation" "orders_db" {
  count               = var.enable_rotation ? 1 : 0
  secret_id           = aws_secretsmanager_secret.orders_db.arn
  rotation_lambda_arn = aws_lambda_function.rotation.arn
  rotate_immediately  = false

  rotation_rules {
    schedule_expression = "rate(30 days)"
    duration            = "2h"
  }

  depends_on = [aws_lambda_permission.secrets_manager]
}
