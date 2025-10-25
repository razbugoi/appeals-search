# Infrastructure Quick Start Guide

This is a condensed version of the infrastructure setup. For detailed instructions, see [DIGITALOCEAN_SETUP.md](./DIGITALOCEAN_SETUP.md).

## Prerequisites

- DigitalOcean account with $150 credit
- SSH key pair generated
- `psql` client installed locally (optional, for testing)

## Quick Setup Steps

### 1. Create Database (5 minutes)

```bash
# In DigitalOcean Console:
# 1. Databases → Create → PostgreSQL 15+ → 1GB RAM, 10GB storage
# 2. Name: appeals-search-db
# 3. Wait for provisioning
# 4. Create database: appeals_search
# 5. Copy connection string

# Connect and enable pgvector:
psql "YOUR_CONNECTION_STRING" -c "CREATE EXTENSION vector;"

# Create connection pool:
# Settings → Connection Pools → Create
# Name: appeals-search-pool, Mode: Transaction, Size: 20
```

### 2. Create Droplet (5 minutes)

```bash
# In DigitalOcean Console:
# 1. Droplets → Create → Ubuntu 22.04 LTS
# 2. 2GB RAM, 1 vCPU, 50GB SSD
# 3. Add SSH key
# 4. Name: appeals-search-droplet
# 5. Wait for provisioning
# 6. Note IP address
```

### 3. Setup Droplet (10 minutes)

```bash
# SSH into droplet
ssh root@YOUR_DROPLET_IP

# Run automated setup
curl -o setup_droplet.sh https://raw.githubusercontent.com/YOUR_REPO/main/scripts/setup_droplet.sh
chmod +x setup_droplet.sh
sudo ./setup_droplet.sh

# Or use our local script:
# scp scripts/setup_droplet.sh root@YOUR_DROPLET_IP:~/
# ssh root@YOUR_DROPLET_IP
# chmod +x setup_droplet.sh
# sudo ./setup_droplet.sh
```

### 4. Configure Environment (2 minutes)

```bash
# On your local machine:
cp .env.example .env

# Edit .env and update:
# - DATABASE_URL (from DigitalOcean)
# - DATABASE_POOL_URL (from connection pool)
# - Other API keys as needed

# Copy to droplet:
scp .env appeals@YOUR_DROPLET_IP:/var/www/appeals-search/
```

### 5. Setup SSL (Optional, 5 minutes)

```bash
# Only if you have a domain name:
ssh appeals@YOUR_DROPLET_IP
sudo apt install certbot python3-certbot-nginx
sudo certbot --nginx -d yourdomain.com
```

### 6. Verify Setup (2 minutes)

```bash
# On droplet:
./scripts/verify_infrastructure.sh

# Or manually:
docker --version
docker-compose --version
systemctl status nginx
sudo ufw status
psql "$DATABASE_URL" -c "SELECT 1;"
```

## What Gets Installed

- ✅ Docker & Docker Compose
- ✅ Nginx web server
- ✅ UFW firewall (ports 22, 80, 443)
- ✅ PostgreSQL client tools
- ✅ Application directory structure
- ✅ SSL certificate (if domain provided)

## Connection Details to Save

```bash
# Database
DATABASE_URL=postgresql://doadmin:PASSWORD@HOST:25060/appeals_search?sslmode=require
DATABASE_POOL_URL=postgresql://doadmin:PASSWORD@HOST:25061/appeals_search?sslmode=require

# Droplet
DROPLET_IP=YOUR_DROPLET_IP
SSH_USER=appeals
SSH_KEY=~/.ssh/id_rsa

# Domain (if applicable)
DOMAIN=yourdomain.com
```

## Quick Commands

```bash
# SSH into droplet
ssh appeals@YOUR_DROPLET_IP

# Check Docker
docker ps
docker-compose ps

# Check Nginx
sudo systemctl status nginx
sudo nginx -t

# View logs
sudo tail -f /var/www/appeals-search/logs/nginx-access.log
sudo tail -f /var/www/appeals-search/logs/nginx-error.log

# Check firewall
sudo ufw status verbose

# Test database connection
psql "$DATABASE_URL" -c "SELECT version();"

# Restart services
sudo systemctl restart nginx
sudo systemctl restart docker
```

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Can't connect to database | Check connection string, verify database is running |
| Can't SSH to droplet | Verify SSH key, check firewall allows port 22 |
| Nginx not accessible | Check UFW status, verify Nginx is running |
| Docker permission denied | Add user to docker group, log out and back in |
| SSL certificate fails | Verify DNS points to droplet, wait for propagation |

## Cost Breakdown

- Database: $15/month
- Droplet: $18/month
- **Total: $33/month** (covered by $150 credit for ~4.5 months)

## Next Steps

1. ✅ Infrastructure provisioned
2. ➡️ Deploy database schema (Task 3)
3. ➡️ Deploy backend application (Task 10)
4. ➡️ Deploy frontend application (Task 13)
5. ➡️ Begin corpus processing (Task 8)

## Support

- Full documentation: [DIGITALOCEAN_SETUP.md](./DIGITALOCEAN_SETUP.md)
- Detailed checklist: [INFRASTRUCTURE_CHECKLIST.md](./INFRASTRUCTURE_CHECKLIST.md)
- DigitalOcean support: https://www.digitalocean.com/support
