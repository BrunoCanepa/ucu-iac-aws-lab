# Imagen más reciente de Amazon Linux 2023
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

resource "aws_instance" "web" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.web.id]
  user_data                   = local.user_data
  user_data_replace_on_change = true

  metadata_options {
    http_tokens = "required" # IMDSv2
  }

  # nginx necesita salida a Internet antes de ejecutar user_data.
  depends_on = [aws_route_table_association.public, aws_vpc_security_group_egress_rule.all]

  # CostCenter y las demás etiquetas comunes se reconcilian desde default_tags.
  tags = { Name = "${local.name}-vm" }

  lifecycle {
    # Una AMI nueva no debe reemplazar la VM en medio del lab
    ignore_changes = [ami]
  }
}
