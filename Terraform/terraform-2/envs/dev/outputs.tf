output "instance_ip" {
  description = "Endereço IP privado de uma instância EC2"
  value       = module.development.instance_ip
}