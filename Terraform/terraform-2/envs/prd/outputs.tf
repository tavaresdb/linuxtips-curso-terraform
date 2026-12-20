output "instance_ip" {
  description = "Endereço IP privado de uma instância EC2"
  value       = module.production.instance_ip
}