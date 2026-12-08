
# Create security group

resource "aws_security_group" "ec2" {
  name        = "gitops-security-group"
  description = "Restricted SSH access"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "SSH from my computer"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "gitops-sg"
  }
}

# Import SSH public key

resource "aws_key_pair" "main" {
  key_name   = "gitops-project-key"
  public_key = file(pathexpand(var.public_key_path))
}
