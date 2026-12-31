terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

variable "vpc_id" {
  type = string
}

variable "tunnel_ipv4_cidrs" {
  description = "Current official Tunnel endpoint IPv4 CIDRs for the chosen region."
  type        = set(string)
  validation {
    condition     = length(var.tunnel_ipv4_cidrs) > 0 && alltrue([for cidr in var.tunnel_ipv4_cidrs : can(cidrnetmask(cidr)) && !endswith(cidr, "/0")])
    error_message = "Provide official Tunnel IPv4 CIDRs, excluding a default route."
  }
}

locals {
  paths = toset(["api", "admin", "blog"])
  endpoints = {
    for pair in setproduct(local.paths, var.tunnel_ipv4_cidrs) :
    "${pair[0]}|${pair[1]}" => { path = pair[0], cidr = pair[1] }
  }
}

resource "aws_security_group" "connector" {
  for_each    = local.paths
  name        = "${each.key}-tunnel-connector"
  description = "Outbound-only Cloudflare Tunnel connector"
  vpc_id      = var.vpc_id
}

resource "aws_security_group" "origin" {
  for_each    = local.paths
  name        = "${each.key}-private-origin"
  description = "Private origin accepting HTTPS from its tunnel connector"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "origin_https" {
  for_each                     = local.paths
  security_group_id            = aws_security_group.origin[each.key].id
  referenced_security_group_id = aws_security_group.connector[each.key].id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

resource "aws_vpc_security_group_egress_rule" "connector_origin" {
  for_each                     = local.paths
  security_group_id            = aws_security_group.connector[each.key].id
  referenced_security_group_id = aws_security_group.origin[each.key].id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

resource "aws_vpc_security_group_egress_rule" "tunnel" {
  for_each          = local.endpoints
  security_group_id = aws_security_group.connector[each.value.path].id
  cidr_ipv4         = each.value.cidr
  ip_protocol       = "tcp"
  from_port         = 7844
  to_port           = 7844
}

variable "ingress_target_sg_ids" {
  description = "Use separate target groups for API and staff workloads."
  type = object({
    api   = string
    admin = string
  })
  validation {
    condition     = var.ingress_target_sg_ids.api != var.ingress_target_sg_ids.admin
    error_message = "The API and admin targets must use different security groups."
  }
}

variable "ssm_endpoint_sg_id" {
  description = "Security group of the blog's private SSM interface endpoints."
  type        = string
}

variable "ingress_target_port" {
  type    = number
  default = 443
}

resource "aws_vpc_security_group_egress_rule" "alb_targets" {
  for_each                     = toset(["api", "admin"])
  security_group_id            = aws_security_group.origin[each.key].id
  referenced_security_group_id = var.ingress_target_sg_ids[each.key]
  ip_protocol                  = "tcp"
  from_port                    = var.ingress_target_port
  to_port                      = var.ingress_target_port
}

resource "aws_vpc_security_group_ingress_rule" "targets_from_albs" {
  for_each                     = toset(["api", "admin"])
  security_group_id            = var.ingress_target_sg_ids[each.key]
  referenced_security_group_id = aws_security_group.origin[each.key].id
  ip_protocol                  = "tcp"
  from_port                    = var.ingress_target_port
  to_port                      = var.ingress_target_port
}

resource "aws_vpc_security_group_egress_rule" "blog_ssm" {
  security_group_id            = aws_security_group.origin["blog"].id
  referenced_security_group_id = var.ssm_endpoint_sg_id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

resource "aws_vpc_security_group_ingress_rule" "ssm_from_blog" {
  security_group_id            = var.ssm_endpoint_sg_id
  referenced_security_group_id = aws_security_group.origin["blog"].id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}
