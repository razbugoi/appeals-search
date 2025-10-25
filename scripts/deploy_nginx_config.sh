#!/bin/bash

# Deploy Nginx Configuration Script
# This script deploys the Nginx configuration for Appeals Search
# Run as: sudo ./deploy_nginx_config.sh

set -e

echo "=========================================="
echo "Deploying Nginx Configuration"
echo "=========================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
    echo "ERROR: Please run as root (use sudo)"
    exit 1
fi

# Check if Nginx is installed
if ! command -v nginx &> /dev/null; then
    echo "ERROR: Nginx is not installed"
    echo "Install with: sudo apt install nginx"
    exit 1
fi

# Prompt for domain name
read -p "Enter your domain name (or press Enter to use localhost/IP): " DOMAIN_NAME

if [ -z "$DOMAIN_NAME" ]; then
    echo "No domain provided. Using development configuration (HTTP only)..."
    USE_SSL=false
else
    echo "Domain: $DOMAIN_NAME"
    read -p "Do you have SSL certificates for this domain? (y/n): " HAS_SSL
    if [ "$HAS_SSL" = "y" ] || [ "$HAS_SSL" = "Y" ]; then
        USE_SSL=true
    else
        USE_SSL=false
        echo "SSL not configured. You can add it later with: sudo certbot --nginx -d $DOMAIN_NAME"
    fi
fi

# Copy configuration file
CONFIG_SOURCE="../config/nginx/appeals-search.conf"
CONFIG_DEST="/etc/nginx/sites-available/appeals-search"

if [ ! -f "$CONFIG_SOURCE" ]; then
    echo "ERROR: Configuration file not found at $CONFIG_SOURCE"
    exit 1
fi

echo "Copying configuration file..."
cp "$CONFIG_SOURCE" "$CONFIG_DEST"

# Update domain name in configuration
if [ -n "$DOMAIN_NAME" ]; then
    echo "Updating domain name in configuration..."
    sed -i "s/yourdomain.com/$DOMAIN_NAME/g" "$CONFIG_DEST"
fi

# If no SSL, comment out SSL-related lines
if [ "$USE_SSL" = false ]; then
    echo "Disabling SSL configuration..."
    sed -i '/listen 443/,/ssl_stapling_verify/s/^/#/' "$CONFIG_DEST"
    sed -i '/ssl_certificate/s/^/#/' "$CONFIG_DEST"
    sed -i '/return 301 https/s/^/#/' "$CONFIG_DEST"
fi

# Create symlink to sites-enabled
echo "Enabling site..."
ln -sf "$CONFIG_DEST" /etc/nginx/sites-enabled/appeals-search

# Remove default site if it exists
if [ -L /etc/nginx/sites-enabled/default ]; then
    echo "Removing default Nginx site..."
    rm /etc/nginx/sites-enabled/default
fi

# Test Nginx configuration
echo "Testing Nginx configuration..."
if nginx -t; then
    echo "Configuration test passed!"
else
    echo "ERROR: Configuration test failed"
    echo "Reverting changes..."
    rm /etc/nginx/sites-enabled/appeals-search
    exit 1
fi

# Reload Nginx
echo "Reloading Nginx..."
systemctl reload nginx

echo ""
echo "=========================================="
echo "Nginx Configuration Deployed Successfully!"
echo "=========================================="
echo ""

if [ -n "$DOMAIN_NAME" ]; then
    if [ "$USE_SSL" = true ]; then
        echo "Your site is available at: https://$DOMAIN_NAME"
    else
        echo "Your site is available at: http://$DOMAIN_NAME"
        echo ""
        echo "To enable SSL, run:"
        echo "  sudo apt install certbot python3-certbot-nginx"
        echo "  sudo certbot --nginx -d $DOMAIN_NAME"
    fi
else
    echo "Your site is available at: http://YOUR_DROPLET_IP"
fi

echo ""
echo "Nginx logs:"
echo "  Access: /var/www/appeals-search/logs/nginx-access.log"
echo "  Error: /var/www/appeals-search/logs/nginx-error.log"
echo ""
echo "To view logs:"
echo "  sudo tail -f /var/www/appeals-search/logs/nginx-access.log"
echo "  sudo tail -f /var/www/appeals-search/logs/nginx-error.log"
echo ""
