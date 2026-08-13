# =============================================================================
# !! NEVER APPLY THIS FILE !!
#
# This Terraform is INTENTIONALLY MISCONFIGURED. It exists so the security
# scanners in this repository have something real to catch, and so the README
# can show what their output looks like. It is excluded from CI scans and from
# any terraform workflow - there is no versions.tf or provider here on purpose,
# and it must never be moved into bootstrap/ or infra/.
#
# Run the scanners against it locally to see them fire:
#   checkov -d examples/insecure
#   tfsec examples/insecure
#   gitleaks detect --no-git --source examples/insecure
# =============================================================================

# BAD: S3 bucket with a public-read ACL and no public access block,
# no encryption configuration, no versioning.
resource "aws_s3_bucket" "public_data" {
  bucket = "totally-not-a-data-breach"
}

resource "aws_s3_bucket_acl" "public_data" {
  bucket = aws_s3_bucket.public_data.id
  acl    = "public-read" # world-readable bucket
}

# BAD: security group open to the entire internet on SSH.
resource "aws_security_group" "wide_open" {
  name        = "wide-open-ssh"
  description = "SSH from anywhere - what could go wrong"

  ingress {
    description = "SSH from the world"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# BAD: unencrypted EBS volume.
resource "aws_ebs_volume" "plaintext" {
  availability_zone = "us-east-1a"
  size              = 8
  encrypted         = false
}

# BAD: hardcoded credentials in source code. These are AWS's official
# *documentation example* values - they are not, and never were, real
# credentials. gitleaks flags them anyway, which is exactly the demo:
# this repo's .gitleaks.toml allow-lists ONLY this directory.
provider "aws" {
  region     = "us-east-1"
  access_key = "AKIAIOSFODNN7EXAMPLE"
  secret_key = "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
}
