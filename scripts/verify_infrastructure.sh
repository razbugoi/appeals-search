#!/bin/bash

# Infrastructure Verification Script
# Verifies that DigitalOcean infrastructure is properly configured
# Run as: ./verify_infrastructure.sh

set -e

echo "=========================================="
echo "Appeals Search Infrastructure Verification"
echo "=========================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check counter
CHECKS_PASSED=0
CHECKS_FAILED=0

# Function to print check result
check_result() {
    if [ $1 -eq 0 ]; then
        echo -e "${GREEN}✓ PASS${NC}: $2"
        ((CHECKS_PASSED++))
    else
        echo -e "${RED}✗ FAIL${NC}: $2"
        ((CHECKS_FAILED++))
    fi
}

# Function to print warning
check_warning() {
    echo -e "${YELLOW}⚠ WARNING${NC}: $1"
}

echo "=== Database Checks ==="
echo ""

# Check if DATABASE_URL is set
if [ -z "$DATABASE_URL" ]; then
    check_warning "DATABASE_URL not set in environment"
    echo "  Please set DATABASE_URL in .env file or environment"
    echo "  For local dev: postgresql://appeals_user:appeals_password@localhost:5432/appeals_search"
    echo "  For production: Use DigitalOcean connection string with sslmode=require"
    ((CHECKS_FAILED++))
else
    check_result 0 "DATABASE_URL is set"
    
    # Check if using connection pool URL
    if [ -n "$DATABASE_POOL_URL" ]; then
        check_result 0 "DATABASE_POOL_URL is configured (recommended for production)"
    fi
    
    # Try to connect to database
    echo "  Testing database connection..."
    if command -v psql &> /dev/null; then
        if psql "$DATABASE_URL" -c "SELECT 1;" &> /dev/null; then
            check_result 0 "Database connection successful"
            
            # Check for pgvector extension
            PGVECTOR_CHECK=$(psql "$DATABASE_URL" -t -c "SELECT 1 FROM pg_extension WHERE extname='vector';" 2>/dev/null | xargs)
            if [ "$PGVECTOR_CHECK" = "1" ]; then
                check_result 0 "pgvector extension is installed"
            else
                check_result 1 "pgvector extension is NOT installed"
                echo "  Run: CREATE EXTENSION vector;"
            fi
        else
            check_result 1 "Cannot connect to database"
            echo "  Check connection string and network access"
        fi
    else
        check_warning "psql not installed, skipping database connection test"
        echo "  Install with: sudo apt install postgresql-client"
    fi
fi

echo ""
echo "=== Droplet Checks ==="
echo ""

# Check Docker installation
if command -v docker &> /dev/null; then
    check_result 0 "Docker is installed ($(docker --version))"
    
    # Check if Docker daemon is running
    if docker ps &> /dev/null; then
        check_result 0 "Docker daemon is running"
    else
        check_result 1 "Docker daemon is not running"
        echo "  Start with: sudo systemctl start docker"
    fi
else
    check_result 1 "Docker is NOT installed"
    echo "  Install with: sudo apt install docker-ce"
fi

# Check Docker Compose installation
if command -v docker-compose &> /dev/null; then
    check_result 0 "Docker Compose is installed ($(docker-compose --version))"
else
    check_result 1 "Docker Compose is NOT installed"
    echo "  Install with: sudo curl -L https://github.com/docker/compose/releases/latest/download/docker-compose-\$(uname -s)-\$(uname -m) -o /usr/local/bin/docker-compose && sudo chmod +x /usr/local/bin/docker-compose"
fi

# Check Nginx installation
if command -v nginx &> /dev/null; then
    check_result 0 "Nginx is installed ($(nginx -v 2>&1))"
    
    # Check if Nginx is running
    if systemctl is-active --quiet nginx; then
        check_result 0 "Nginx is running"
    else
        check_result 1 "Nginx is NOT running"
        echo "  Start with: sudo systemctl start nginx"
    fi
else
    check_result 1 "Nginx is NOT installed"
    echo "  Install with: sudo apt install nginx"
fi

# Check UFW firewall
if command -v ufw &> /dev/null; then
    check_result 0 "UFW firewall is installed"
    
    # Check if UFW is active
    if sudo ufw status | grep -q "Status: active"; then
        check_result 0 "UFW firewall is active"
        
        # Check required ports
        UFW_STATUS=$(sudo ufw status numbered)
        
        if echo "$UFW_STATUS" | grep -q "22/tcp"; then
            check_result 0 "Port 22 (SSH) is allowed"
        else
            check_result 1 "Port 22 (SSH) is NOT allowed"
            echo "  Allow with: sudo ufw allow 22/tcp"
        fi
        
        if echo "$UFW_STATUS" | grep -q "80/tcp"; then
            check_result 0 "Port 80 (HTTP) is allowed"
        else
            check_result 1 "Port 80 (HTTP) is NOT allowed"
            echo "  Allow with: sudo ufw allow 80/tcp"
        fi
        
        if echo "$UFW_STATUS" | grep -q "443/tcp"; then
            check_result 0 "Port 443 (HTTPS) is allowed"
        else
            check_result 1 "Port 443 (HTTPS) is NOT allowed"
            echo "  Allow with: sudo ufw allow 443/tcp"
        fi
    else
        check_result 1 "UFW firewall is NOT active"
        echo "  Enable with: sudo ufw enable"
    fi
else
    check_result 1 "UFW firewall is NOT installed"
    echo "  Install with: sudo apt install ufw"
fi

# Check SSL certificate (Certbot)
if command -v certbot &> /dev/null; then
    check_result 0 "Certbot is installed"
    
    # Check for certificates
    if sudo certbot certificates 2>/dev/null | grep -q "Certificate Name"; then
        check_result 0 "SSL certificates found"
    else
        check_warning "No SSL certificates found"
        echo "  Obtain with: sudo certbot --nginx -d yourdomain.com"
    fi
else
    check_warning "Certbot is NOT installed (optional for SSL)"
    echo "  Install with: sudo apt install certbot python3-certbot-nginx"
fi

# Check application directory structure
echo ""
echo "=== Application Directory Checks ==="
echo ""

if [ -d "/var/www/appeals-search" ]; then
    check_result 0 "Application directory exists"
    
    for dir in backend frontend logs backups; do
        if [ -d "/var/www/appeals-search/$dir" ]; then
            check_result 0 "Subdirectory '$dir' exists"
        else
            check_result 1 "Subdirectory '$dir' does NOT exist"
            echo "  Create with: sudo mkdir -p /var/www/appeals-search/$dir"
        fi
    done
else
    check_result 1 "Application directory does NOT exist"
    echo "  Create with: sudo mkdir -p /var/www/appeals-search/{backend,frontend,logs,backups}"
fi

# Check .env file
if [ -f ".env" ]; then
    check_result 0 ".env file exists in current directory"
else
    check_warning ".env file not found in current directory"
    echo "  Create from template: cp .env.example .env"
fi

# Summary
echo ""
echo "=========================================="
echo "Verification Summary"
echo "=========================================="
echo -e "${GREEN}Checks Passed: $CHECKS_PASSED${NC}"
echo -e "${RED}Checks Failed: $CHECKS_FAILED${NC}"
echo ""

if [ $CHECKS_FAILED -eq 0 ]; then
    echo -e "${GREEN}✓ All checks passed! Infrastructure is ready.${NC}"
    exit 0
else
    echo -e "${RED}✗ Some checks failed. Please review the output above.${NC}"
    exit 1
fi
