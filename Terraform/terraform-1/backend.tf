// DOCs utilizadas como referência: https://developer.hashicorp.com/terraform/language/backend/s3, https://developer.hashicorp.com/terraform/language/backend/s3#state-locking e https://developer.hashicorp.com/terraform/language/state/locking

terraform {
  backend "s3" {
    bucket       = "descomplicando-terraform-mesa-tavares"
    key          = "mesa-tavares-backend.tfstate"
    region       = "us-east-2"
    use_lockfile = true
  }
}