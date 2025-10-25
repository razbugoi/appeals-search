#!/bin/bash

# DigitalOcean Droplet Setup Script
# This script automates the installation of Docker, Docker Compose, Nginx, and firewall configuration
# Run as: sudo ./setup_droplet.sh

set -e  # Exit on error

echo "=========================================="
echo "Appeals Search Droplet Setup"
echo "=========================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
    echo "ERROR: Please run as root (use sudo)"
    exit 1
fi

# Update system packages
echo "[1/6] Updating system packages..."
apt update && apt upgrade -y

# Install Docker
echo "[2/6] Installing Docker..."
apt install -y apt-transport-https ca-certificates curl software-properties-common gnupg lsb-release

# Add Docker's official GPG key
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg

# Set up Docker repository
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install Docker Engine
apt update
apt install -y docker-ce docker-ce-cli containerd.io

# Start and enable Docker
systemctl start docker
systemctl enable docker

# Verify Docker installation
docker --version

# Install Docker Compose
echo "[3/6] Installing Docker Compose..."
DOCKER_COMPOSE_VERSION=$(curl -s https://api.github.com/repos/docker/compose/releases/latest | grep 'tag_name' | cut -d\" -f4)
curl -L "https://github.com/docker/compose/releases/download/${DOCKER_COMPOSE_VERSION}/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

# Verify Docker Compose installation
docker-compose --version

# Add current user to docker group (if not root)
if [ -n "$SUDO_USER" ]; then
    echo "Adding $SUDO_USER to docker group..."
    usermod -aG docker $SUDO_USER
fi

# Configure UFW Firewall
echo "[4/6] Configuring UFW firewall..."
apt install -y ufw

# Set default policies
ufw default deny incoming
ufw default allow outgoing

# Allow SSH (port 22)
ufw allow 22/tcp comment 'SSH'

# Allow HTTP (port 80)
ufw allow 80/tcp comment 'HTTP'

# Allow HTTPS (port 443)
ufw allow 443/tcp comment 'HTTPS'

# Enable UFW (non-interactive)
echo "y" | ufw enable

# Show firewall status
ufw status verbose

# Install Nginx
echo "[5/6] Installing Nginx..."
apt install -y nginx

# Start and enable Nginx
systemctl start nginx
systemctl enable nginx

# Verify Nginx installation
systemctl status nginx --no-pager

# Create application directory structure
echo "[6/6] Creating application directories..."
mkdir -p /var/www/appeals-search/{backend,frontend,logs,backups}

# Set ownership to sudo user if available
if [ -n "$SUDO_USER" ]; then
    chown -R $SUDO_USER:$SUDO_USER /var/www/appeals-search
fi

# Install additional useful tools
echo "Installing additional tools..."
apt install -y htop vim git curl wget unzip

echo ""
echo "=========================================="
echo "Setup Complete!"
echo "=========================================="
echo ""
echo "Installed components:"
echo "  - Docker: $(docker --version)"
echo "  - Docker Compose: $(docker-compose --version)"
echo "  - Nginx: $(nginx -v 2>&1)"
echo "  - UFW Firewall: Enabled"
echo ""
echo "Firewall rules:"
ufw status numbered
echo ""
echo "Application directory: /var/www/appeals-search"
echo ""
echo "Next steps:"
echo "  1. Log out and log back in for docker group changes to take effect"
echo "  2. Install SSL certificate with Certbot (if you have a domain)"
echo "  3. Configure Nginx for your application"
echo "  4. Deploy your application"
echo ""
echo "To install SSL certificate (requires domain):"
echo "  sudo apt install certbot python3-certbot-nginx"
echo "  sudo certbot --nginx -d yourdomain.com"
echo ""
