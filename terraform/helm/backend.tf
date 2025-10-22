terraform {
  backend "s3" {
    bucket         = "emmanuel-tf-state-09112025"   # Use the same or a dedicated S3 bucket
    key            = "helm/terraform.tfstate"       # Separate path for Helm layer
    region         = "us-east-1"
    dynamodb_table = "terraform-locks"              # Shared DynamoDB lock table
    encrypt        = true
  }
}
