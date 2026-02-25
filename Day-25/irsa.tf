# IRSA: let the "reports" service account in namespace "shop" read one S3 bucket only.
locals {
  oidc_host = replace(module.eks.oidc_provider_url, "https://", "")
}

data "aws_iam_policy_document" "reports_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values   = ["system:serviceaccount:shop:reports"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "reports_s3" {
  statement {
    actions   = ["s3:GetObject", "s3:ListBucket"]
    resources = ["arn:aws:s3:::acme-reports-prod", "arn:aws:s3:::acme-reports-prod/*"]
  }
}

resource "aws_iam_role" "reports_irsa" {
  name               = "${var.cluster_name}-s3-reader-irsa"
  assume_role_policy = data.aws_iam_policy_document.reports_trust.json
}

resource "aws_iam_role_policy" "reports_s3" {
  name   = "reports-s3-read"
  role   = aws_iam_role.reports_irsa.id
  policy = data.aws_iam_policy_document.reports_s3.json
}

# Kubernetes side (annotate the ServiceAccount):
#   apiVersion: v1
#   kind: ServiceAccount
#   metadata:
#     name: reports
#     namespace: shop
#     annotations:
#       eks.amazonaws.com/role-arn: <output reports_irsa_role_arn>
