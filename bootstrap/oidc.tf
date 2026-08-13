# GitHub Actions OIDC identity provider.
#
# This is the trust anchor for the whole pipeline: it tells AWS IAM to accept
# JWTs issued by GitHub's token service. Only one of these can exist per URL
# per AWS account, so if you already federate GitHub Actions elsewhere in the
# account, import the existing provider instead of creating a second one.

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]

  # Well-known thumbprint approach: since mid-2023 AWS validates GitHub's TLS
  # certificate chain against trusted root CAs automatically, so this value is
  # effectively ignored for token.actions.githubusercontent.com. The API still
  # accepts (and older tooling expects) the field, so the long-published
  # GitHub Actions thumbprint is pinned here for compatibility.
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}
