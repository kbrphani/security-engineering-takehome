variable "region" {
  type    = string
  default = "eu-west-1"
}

variable "account_id" {
  type    = string
  default = "111122223333"
}

variable "eks_oidc_issuer" {
  description = "EKS IAM OIDC issuer host/path, without https://."
  type        = string
}

variable "github_repo" {
  type    = string
  default = "learnapp/platform-gitops"
}

variable "ecr_repository_name" {
  type    = string
  default = "orders-api"
}

variable "rotation_artifact_bucket" {
  type = string
}

variable "rotation_artifact_key" {
  type = string
}

variable "rotation_artifact_version" {
  description = "Version ID for the reviewed AWS PostgreSQL multi-user Lambda ZIP."
  type        = string
}

variable "rotation_artifact_sha256" {
  description = "Base64-encoded SHA-256 of the reviewed ZIP."
  type        = string
}

variable "rotation_subnet_ids" {
  description = "Private subnets with connectivity to Postgres and Secrets Manager."
  type        = set(string)
}

variable "rotation_security_group_id" {
  description = "Dedicated security group with egress to Postgres and Secrets Manager."
  type        = string
}

variable "database_rotation_admin_secret_arn" {
  description = "Existing secret holding credentials used only by the PostgreSQL rotation function."
  type        = string
}

variable "database_rotation_admin_kms_key_arn" {
  description = "Customer-managed key for the admin secret, if it uses one."
  type        = string
  default     = null
}

variable "enable_rotation" {
  description = "Enable after seeding the initial version and certifying the staging rollover."
  type        = bool
  default     = false
}
