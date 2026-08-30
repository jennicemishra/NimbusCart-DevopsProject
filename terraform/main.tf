################################################################################
# Provider
################################################################################

provider "aws" {
  region = var.aws_region
}

################################################################################
# Data Sources
################################################################################

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "current" {}

# Latest Ubuntu 26.04 LTS AMI
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-*ubuntu-*-26.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

################################################################################
# VPC A — app-vpc (10.0.0.0/16)
################################################################################

resource "aws_vpc" "app_vpc" {
  cidr_block           = var.app_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "nimbuscart-app-vpc"
  }
}

# Public Subnet (Web Tier) — AZ-a
resource "aws_subnet" "public_subnet" {
  vpc_id                  = aws_vpc.app_vpc.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "nimbuscart-public-subnet"
  }
}

# Private Subnet (App Tier) — AZ-a
resource "aws_subnet" "private_subnet" {
  vpc_id            = aws_vpc.app_vpc.id
  cidr_block        = var.private_subnet_cidr
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "nimbuscart-private-subnet"
  }
}

# Internet Gateway
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.app_vpc.id

  tags = {
    Name = "nimbuscart-igw"
  }
}

# Elastic IP for NAT Gateway
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "nimbuscart-nat-eip"
  }

  depends_on = [aws_internet_gateway.igw]
}

# NAT Gateway (in public subnet)
resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public_subnet.id

  tags = {
    Name = "nimbuscart-nat-gateway"
  }

  depends_on = [aws_internet_gateway.igw]
}

# Public Route Table
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.app_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "nimbuscart-public-rt"
  }
}

resource "aws_route_table_association" "public_rta" {
  subnet_id      = aws_subnet.public_subnet.id
  route_table_id = aws_route_table.public_rt.id
}

# Private Route Table
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.app_vpc.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name = "nimbuscart-private-rt"
  }
}

resource "aws_route_table_association" "private_rta" {
  subnet_id      = aws_subnet.private_subnet.id
  route_table_id = aws_route_table.private_rt.id
}

################################################################################
# VPC B — data-vpc (10.1.0.0/16)
################################################################################

resource "aws_vpc" "data_vpc" {
  cidr_block           = var.data_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "nimbuscart-data-vpc"
  }
}

# Data Subnet A — AZ-a (RDS requires subnets in at least 2 AZs)
resource "aws_subnet" "data_subnet_a" {
  vpc_id            = aws_vpc.data_vpc.id
  cidr_block        = var.data_subnet_cidr_a
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "nimbuscart-data-subnet-a"
  }
}

# Data Subnet B — AZ-b
resource "aws_subnet" "data_subnet_b" {
  vpc_id            = aws_vpc.data_vpc.id
  cidr_block        = var.data_subnet_cidr_b
  availability_zone = data.aws_availability_zones.available.names[1]

  tags = {
    Name = "nimbuscart-data-subnet-b"
  }
}

# Data VPC Route Table
resource "aws_route_table" "data_rt" {
  vpc_id = aws_vpc.data_vpc.id

  tags = {
    Name = "nimbuscart-data-rt"
  }
}

resource "aws_route_table_association" "data_rta_a" {
  subnet_id      = aws_subnet.data_subnet_a.id
  route_table_id = aws_route_table.data_rt.id
}

resource "aws_route_table_association" "data_rta_b" {
  subnet_id      = aws_subnet.data_subnet_b.id
  route_table_id = aws_route_table.data_rt.id
}

################################################################################
# VPC Peering — app-vpc ↔ data-vpc
################################################################################

resource "aws_vpc_peering_connection" "app_to_data" {
  vpc_id      = aws_vpc.app_vpc.id
  peer_vpc_id = aws_vpc.data_vpc.id
  auto_accept = true

  tags = {
    Name = "nimbuscart-app-to-data-peering"
  }
}

# Route from app-vpc private subnet → data-vpc via peering
resource "aws_route" "app_to_data" {
  route_table_id            = aws_route_table.private_rt.id
  destination_cidr_block    = var.data_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.app_to_data.id
}

# Return route from data-vpc → app-vpc via peering
resource "aws_route" "data_to_app" {
  route_table_id            = aws_route_table.data_rt.id
  destination_cidr_block    = var.app_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.app_to_data.id
}

################################################################################
# Security Groups
################################################################################

# Web Tier SG
resource "aws_security_group" "web_sg" {
  name        = "nimbuscart-web-sg"
  description = "Allow HTTP from internet, SSH for admin"
  vpc_id      = aws_vpc.app_vpc.id

  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH access"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "nimbuscart-web-sg"
  }
}

# App Tier SG
resource "aws_security_group" "app_sg" {
  name        = "nimbuscart-app-sg"
  description = "Allow API traffic from Web Tier and SSH from Web Tier"
  vpc_id      = aws_vpc.app_vpc.id

  ingress {
    description     = "API from Web Tier"
    from_port       = 5000
    to_port         = 5000
    protocol        = "tcp"
    security_groups = [aws_security_group.web_sg.id]
  }

  ingress {
    description     = "SSH from Web Tier (bastion)"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.web_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "nimbuscart-app-sg"
  }
}

# Data Tier SG
resource "aws_security_group" "data_sg" {
  name        = "nimbuscart-data-sg"
  description = "Allow MySQL from App Tier only"
  vpc_id      = aws_vpc.data_vpc.id

  ingress {
    description = "MySQL from App Tier (via peering)"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = [var.private_subnet_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "nimbuscart-data-sg"
  }
}

################################################################################
# RDS — MySQL in data-vpc
################################################################################

resource "aws_db_subnet_group" "data" {
  name       = "nimbuscart-db-subnet-group"
  subnet_ids = [aws_subnet.data_subnet_a.id, aws_subnet.data_subnet_b.id]

  tags = {
    Name = "nimbuscart-db-subnet-group"
  }
}

resource "aws_db_instance" "nimbuscart" {
  identifier             = "nimbuscart-db"
  engine                 = "mysql"
  engine_version         = "8.0"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  db_name                = var.db_name
  username               = var.db_user
  password               = var.db_password
  db_subnet_group_name   = aws_db_subnet_group.data.name
  vpc_security_group_ids = [aws_security_group.data_sg.id]
  skip_final_snapshot    = true
  publicly_accessible    = false

  tags = {
    Name = "nimbuscart-db"
  }
}

################################################################################
# ECR — Container Registry for the API image
################################################################################

resource "aws_ecr_repository" "nimbuscart_api" {
  name                 = "nimbuscart-api"
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  tags = {
    Name = "nimbuscart-api"
  }
}

# Build and push Docker image to ECR using local-exec
resource "null_resource" "docker_push" {
  provisioner "local-exec" {
    working_dir = "${path.module}/.."
    command     = <<-EOT
      aws ecr get-login-password --region ${var.aws_region} | \
        docker login --username AWS --password-stdin ${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com

      docker build -t nimbuscart-api ./app/api/

      docker tag nimbuscart-api:latest ${aws_ecr_repository.nimbuscart_api.repository_url}:latest

      docker push ${aws_ecr_repository.nimbuscart_api.repository_url}:latest
    EOT
  }

  triggers = {
    always_run = timestamp()
  }

  depends_on = [aws_ecr_repository.nimbuscart_api]
}

################################################################################
# IAM — Instance Profile for App Tier EC2 (ECR pull permissions)
################################################################################

resource "aws_iam_role" "app_tier_role" {
  name = "nimbuscart-app-tier-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "nimbuscart-app-tier-role"
  }
}

resource "aws_iam_role_policy" "app_tier_ecr_policy" {
  name = "nimbuscart-ecr-pull-policy"
  role = aws_iam_role.app_tier_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:GetAuthorizationToken",
          "ecr:BatchCheckLayerAvailability"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "app_tier_profile" {
  name = "nimbuscart-app-tier-profile"
  role = aws_iam_role.app_tier_role.name
}

################################################################################
# EC2 — App Tier (Private Subnet) — uses remote-exec via bastion (web tier)
################################################################################

resource "aws_instance" "app_tier" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.private_subnet.id
  vpc_security_group_ids = [aws_security_group.app_sg.id]
  key_name               = var.key_name
  iam_instance_profile   = aws_iam_instance_profile.app_tier_profile.name

  tags = {
    Name = "nimbuscart-app-tier"
  }

  depends_on = [
    null_resource.docker_push,
    aws_db_instance.nimbuscart,
    aws_nat_gateway.nat,
    aws_instance.web_tier
  ]

  # SSH connection through the Web Tier as a bastion host
  connection {
    type                = "ssh"
    user                = "ubuntu"
    private_key         = file(var.key_file)
    host                = self.private_ip
    bastion_host        = aws_instance.web_tier.public_ip
    bastion_user        = "ubuntu"
    bastion_private_key = file(var.key_file)
    timeout             = "5m"
  }

  # Deploy the API application using remote-exec
  provisioner "remote-exec" {
    inline = [
      "#!/bin/bash",
      "set -ex",
      "# Install Docker",
      "sudo apt-get update -y",
      "sudo apt-get install -y docker.io awscli",
      "sudo systemctl start docker",
      "sudo systemctl enable docker",
      "sudo usermod -aG docker ubuntu",
      "# Login to ECR",
      "sudo aws ecr get-login-password --region ${var.aws_region} | sudo docker login --username AWS --password-stdin ${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com",
      "# Pull and run the API container",
      "sudo docker pull ${aws_ecr_repository.nimbuscart_api.repository_url}:latest",
      "sudo docker run -d --name nimbuscart-api --restart always -p 5000:5000 -e DB_HOST=${aws_db_instance.nimbuscart.address} -e DB_PORT=3306 -e DB_NAME=${var.db_name} -e DB_USER=${var.db_user} -e DB_PASSWORD=${var.db_password} ${aws_ecr_repository.nimbuscart_api.repository_url}:latest",
      "echo 'App Tier deployment complete!'"
    ]
  }
}

################################################################################
# EC2 — Web Tier (Public Subnet) — uses file + remote-exec provisioners
################################################################################

resource "aws_instance" "web_tier" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public_subnet.id
  vpc_security_group_ids      = [aws_security_group.web_sg.id]
  key_name                    = var.key_name
  associate_public_ip_address = true

  tags = {
    Name = "nimbuscart-web-tier"
  }

  connection {
    type        = "ssh"
    user        = "ubuntu"
    private_key = file(var.key_file)
    host        = self.public_ip
    timeout     = "5m"
  }

  # Upload frontend files to the EC2 instance
  provisioner "file" {
    source      = "${path.module}/../app/frontend/index.html"
    destination = "/tmp/index.html"
  }

  # Install nginx, deploy frontend, and configure reverse proxy
  provisioner "remote-exec" {
    inline = [
      "#!/bin/bash",
      "set -ex",
      "# Install nginx",
      "sudo apt-get update -y",
      "sudo apt-get install -y nginx",
      "sudo systemctl start nginx",
      "sudo systemctl enable nginx",
      "# Deploy frontend files",
      "sudo cp /tmp/index.html /var/www/html/index.html",
      "# Create app.js with empty API_BASE (nginx proxies /api/)",
      "sudo tee /var/www/html/app.js > /dev/null << 'APPJS'",
      "const API_BASE = \"\";",
      "const addForm     = document.getElementById(\"add-form\");",
      "const btnSubmit   = document.getElementById(\"btn-submit\");",
      "const formError   = document.getElementById(\"form-error\");",
      "const formSuccess = document.getElementById(\"form-success\");",
      "const tableArea   = document.getElementById(\"table-area\");",
      "const inputName   = document.getElementById(\"input-name\");",
      "const inputPrice  = document.getElementById(\"input-price\");",
      "const inputStock  = document.getElementById(\"input-stock\");",
      "function showAlert(el, msg) {",
      "  el.textContent = msg;",
      "  el.style.display = \"block\";",
      "  setTimeout(function() { el.style.display = \"none\"; }, 4000);",
      "}",
      "function hideAlerts() {",
      "  formError.style.display = \"none\";",
      "  formSuccess.style.display = \"none\";",
      "}",
      "function stockBadge(stock) {",
      "  var cls = stock > 10 ? \"bg-emerald-50 text-emerald-600\" : \"bg-red-50 text-red-600\";",
      "  return '<span class=\"inline-block px-2.5 py-0.5 rounded-full text-xs font-semibold ' + cls + '\">' + stock + '</span>';",
      "}",
      "function escapeHtml(str) {",
      "  var d = document.createElement(\"div\");",
      "  d.textContent = str;",
      "  return d.innerHTML;",
      "}",
      "async function loadProducts() {",
      "  tableArea.innerHTML = '<div class=\"text-center py-8 text-gray-500\"><div class=\"inline-block w-5 h-5 border-[3px] border-slate-200 border-t-indigo-600 rounded-full animate-spin mb-2\"></div><br/>Loading products...</div>';",
      "  try {",
      "    var res = await fetch(API_BASE + \"/api/items\");",
      "    if (!res.ok) throw new Error(\"Server responded \" + res.status);",
      "    var items = await res.json();",
      "    if (items.length === 0) {",
      "      tableArea.innerHTML = '<div class=\"text-center py-10 px-4 text-gray-500 text-sm\"><div class=\"text-3xl mb-2\">📭</div>No products yet - add one above!</div>';",
      "      return;",
      "    }",
      "    var rows = items.map(function(i) {",
      "      return '<tr class=\"hover:bg-slate-100 transition-colors\">' +",
      "        '<td class=\"px-3.5 py-3 text-sm border-b border-slate-200\">' + i.id + '</td>' +",
      "        '<td class=\"px-3.5 py-3 text-sm border-b border-slate-200\">' + escapeHtml(i.name) + '</td>' +",
      "        '<td class=\"px-3.5 py-3 text-sm border-b border-slate-200\">$' + Number(i.price).toFixed(2) + '</td>' +",
      "        '<td class=\"px-3.5 py-3 text-sm border-b border-slate-200\">' + stockBadge(i.stock) + '</td></tr>';",
      "    }).join(\"\");",
      "    tableArea.innerHTML = '<div class=\"overflow-x-auto\"><table class=\"w-full border-collapse\"><thead><tr>' +",
      "      '<th class=\"text-left text-[11px] font-semibold uppercase tracking-wider text-gray-500 px-3.5 py-2.5 border-b-2 border-slate-200\">ID</th>' +",
      "      '<th class=\"text-left text-[11px] font-semibold uppercase tracking-wider text-gray-500 px-3.5 py-2.5 border-b-2 border-slate-200\">Name</th>' +",
      "      '<th class=\"text-left text-[11px] font-semibold uppercase tracking-wider text-gray-500 px-3.5 py-2.5 border-b-2 border-slate-200\">Price</th>' +",
      "      '<th class=\"text-left text-[11px] font-semibold uppercase tracking-wider text-gray-500 px-3.5 py-2.5 border-b-2 border-slate-200\">Stock</th>' +",
      "      '</tr></thead><tbody>' + rows + '</tbody></table></div>';",
      "  } catch (err) {",
      "    tableArea.innerHTML = '<div class=\"text-center py-10 px-4 text-red-600 text-sm\"><div class=\"text-3xl mb-2\">⚠️</div>Failed to load products: ' + escapeHtml(err.message) + '</div>';",
      "  }",
      "}",
      "addForm.addEventListener(\"submit\", async function(e) {",
      "  e.preventDefault();",
      "  hideAlerts();",
      "  btnSubmit.disabled = true;",
      "  btnSubmit.textContent = \"Adding...\";",
      "  var payload = {",
      "    name:  inputName.value.trim(),",
      "    price: parseFloat(inputPrice.value),",
      "    stock: parseInt(inputStock.value, 10),",
      "  };",
      "  try {",
      "    var res = await fetch(API_BASE + \"/api/items\", {",
      "      method: \"POST\",",
      "      headers: { \"Content-Type\": \"application/json\" },",
      "      body: JSON.stringify(payload),",
      "    });",
      "    if (!res.ok) {",
      "      var body = await res.json().catch(function() { return {}; });",
      "      throw new Error(body.error || \"Server responded \" + res.status);",
      "    }",
      "    var created = await res.json();",
      "    showAlert(formSuccess, 'Added \"' + created.name + '\" (id: ' + created.id + ')');",
      "    addForm.reset();",
      "    await loadProducts();",
      "  } catch (err) {",
      "    showAlert(formError, err.message);",
      "  } finally {",
      "    btnSubmit.disabled = false;",
      "    btnSubmit.textContent = \"Add\";",
      "  }",
      "});",
      "loadProducts();",
      "APPJS",
      "echo 'Frontend files deployed!'",
    ]
  }
}

# Configure nginx reverse proxy AFTER app_tier is created (need its private IP)
resource "null_resource" "nginx_config" {
  depends_on = [aws_instance.web_tier, aws_instance.app_tier]

  connection {
    type        = "ssh"
    user        = "ubuntu"
    private_key = file(var.key_file)
    host        = aws_instance.web_tier.public_ip
    timeout     = "5m"
  }

  provisioner "remote-exec" {
    inline = [
      "#!/bin/bash",
      "set -ex",
      "# Create nginx reverse proxy config pointing to App Tier",
      "sudo tee /etc/nginx/conf.d/nimbuscart.conf > /dev/null << 'NGINXEOF'",
      "server {",
      "    listen 80;",
      "    server_name _;",
      "    location / {",
      "        root /var/www/html;",
      "        index index.html;",
      "    }",
      "    location /api/ {",
      "        proxy_pass http://${aws_instance.app_tier.private_ip}:5000/api/;",
      "        proxy_set_header Host $host;",
      "        proxy_set_header X-Real-IP $remote_addr;",
      "    }",
      "}",
      "NGINXEOF",
      "# Remove default config to avoid conflicts",
      "sudo rm -f /etc/nginx/sites-enabled/default 2>/dev/null || true",
      "sudo rm -f /etc/nginx/conf.d/default.conf 2>/dev/null || true",
      "# Restart nginx",
      "sudo systemctl restart nginx",
      "echo 'Nginx reverse proxy configured!'"
    ]
  }
}
