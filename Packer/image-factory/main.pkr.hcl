// Ref.: https://developer.hashicorp.com/packer/integrations/hashicorp/amazon/latest/components/builder/ebs#basic-example

// To make Packer read these variables from the environment into the var object,
// set the environment variables to have the same name as the declared
// variables, with the prefix PKR_VAR_.

// There are other ways to [set variables](/packer/docs/templates/hcl_templates/variables#assigning-values-to-build-variables)
// including from a var file or as a command argument.

// export PKR_VAR_aws_access_key=$YOURKEY
variable "aws_access_key" {
  type = string
}

// export PKR_VAR_aws_secret_key=$YOURSECRETKEY
variable "aws_secret_key" {
  type = string
}

source "amazon-ebs" "basic-example" {
  access_key    = var.aws_access_key
  secret_key    = var.aws_secret_key
  region        = "us-east-2"
  source_ami_filter {
    filters = {
       virtualization-type = "hvm"
       name                = "ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"
       root-device-type    = "ebs"
    }
    owners      = ["099720109477"]
    most_recent = true
  }
  instance_type = "t3.micro" // Oferta destinada pra máquina intermediária, não a máquina destino
  ssh_username  = "ubuntu"
  ami_name      =  "Imagem base {{timestamp}}"
  tags = {
    OS_Version    = "Ubuntu"
    Base_AMI_ID   = "{{ .SourceAMI }}"
    Base_AMI_Name = "{{ .SourceAMIName }}"
    Type          = "Base/Pg"
    Owner         = "Infra"
  }
}

build {
  sources = [
    "source.amazon-ebs.basic-example"
  ]

  /* Commented block as the project evolves
  provisioner "shell" {
    inline = [
        "sudo apt-get update",
        "sudo apt-get install nginx -y"
    ]
  }
  */

  provisioner "ansible" {
    playbook_file = "./ansible/playbook.yaml"
  }
}
