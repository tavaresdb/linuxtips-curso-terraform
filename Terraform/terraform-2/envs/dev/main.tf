module "development" {
  source = "git@github.com:tavaresdb/module-mesa?ref=1.2.0"
  // tag_name = "HelloWorld-Dev"
  instances = {
    app = {
      instance_type = "t2.micro"
      tag_name      = "HelloWorld-Dev"
    }
    db = {
      instance_type = "t3.micro"
      tag_name      = "HelloWorld-Dev"
    }
  }  
  extras_volumes = {
    sdb = {
      device_name = "dev/sdb"
      volume_size = 50
    }
    sdc = {
      device_name = "dev/sdc"
      volume_size = 50
    }
  }
}
