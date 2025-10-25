# Infrastructure Setup Checklist

Use this checklist to track your progress through the DigitalOcean infrastructure setup.

## Task 2.1: Provision DigitalOcean Managed PostgreSQL Database

### Database Cluster Creation
- [ ] Log in to DigitalOcean Console
- [ ] Navigate to Databases → Create Database Cluster
- [ ] Select PostgreSQL version 15 or higher
- [ ] Choose datacenter region (e.g., London for UK users)
- [ ] Select Basic plan with 1GB RAM, 10GB storage
- [ ] Name cluster: `appeals-search-db`
- [ ] Click Create Database Cluster
- [ ] Wait for provisioning to complete (2-5 minutes)

### Database Setup
- [ ] Create database named `appeals_search`
- [ ] Copy connection string from Connection Details tab
- [ ] Connect to database using psql or Console
- [ ] Run: `CREATE EXTENSION IF NOT EXISTS vector;`
- [ ] Verify extension: `\dx` (should show 'vector' in list)

### Connection Pool Configuration
- [ ] Go to Settings tab → Connection Pools
- [ ] Create connection pool:
  - Pool Name: `appeals-search-pool`
  - Database: `appeals_search`
  - Mode: Transaction
  - Pool Size: 20
- [ ] Copy Connection Pool String

### SSL Configuration
- [ ] Verify connection string includes `sslmode=require`
- [ ] (Optional) Download CA certificate for additional security
- [ ] Save as `ca-certificate.crt` in project root

### Environment Variables
- [ ] Copy `.env.example` to `.env`
- [ ] Update `DATABASE_URL` with actual connection string
- [ ] Update `DATABASE_POOL_URL` with connection pool string
- [ ] Verify all database credentials are correct
- [ ] **DO NOT commit .env file to git**

### Verification
- [ ] Test connection: `psql "$DATABASE_URL" -c "SELECT 1;"`
- [ ] Verify pgvector: `psql "$DATABASE_URL" -c "SELECT * FROM pg_extension WHERE extname='vector';"`
- [ ] Check connection pool is accessible

**Estimated Time:** 15-20 minutes  
**Cost:** $15/month (covered by DigitalOcean credit)

---

## Task 2.2: Provision DigitalOcean Droplet

### Droplet Creation
- [ ] Navigate to Droplets → Create Droplet
- [ ] Select Ubuntu 22.04 LTS x64
- [ ] Choose Basic plan: 2GB RAM, 1 vCPU, 50GB SSD
- [ ] Select same datacenter region as database
- [ ] Add SSH key for authentication
- [ ] Set hostname: `appeals-search-droplet`
- [ ] Add tags: `appeals-search`, `production`
- [ ] Click Create Droplet
- [ ] Wait for provisioning (1-2 minutes)
- [ ] Note the Public IPv4 address: `___________________`

### Initial SSH Setup
- [ ] SSH into droplet: `ssh root@YOUR_DROPLET_IP`
- [ ] Update system: `apt update && apt upgrade -y`
- [ ] Create non-root user: `adduser appeals`
- [ ] Add to sudo group: `usermod -aG sudo appeals`
- [ ] Copy SSH keys: `rsync --archive --chown=appeals:appeals ~/.ssh /home/appeals`
- [ ] Exit and reconnect as new user: `ssh appeals@YOUR_DROPLET_IP`

### Automated Setup (Recommended)
- [ ] Copy `scripts/setup_droplet.sh` to droplet
- [ ] Make executable: `chmod +x setup_droplet.sh`
- [ ] Run: `sudo ./setup_droplet.sh`
- [ ] Wait for completion (5-10 minutes)
- [ ] Log out and log back in for group changes

### Manual Setup (Alternative)
If you prefer manual installation:

#### Docker Installation
- [ ] Install prerequisites: `apt-transport-https`, `ca-certificates`, `curl`
- [ ] Add Docker GPG key
- [ ] Add Docker repository
- [ ] Install Docker CE: `apt install docker-ce docker-ce-cli containerd.io`
- [ ] Start Docker: `systemctl start docker`
- [ ] Enable Docker: `systemctl enable docker`
- [ ] Verify: `docker --version`

#### Docker Compose Installation
- [ ] Download latest Docker Compose
- [ ] Install to `/usr/local/bin/docker-compose`
- [ ] Make executable: `chmod +x /usr/local/bin/docker-compose`
- [ ] Verify: `docker-compose --version`

#### User Permissions
- [ ] Add user to docker group: `usermod -aG docker $USER`
- [ ] Log out and log back in

### Firewall Configuration (UFW)
- [ ] Install UFW: `apt install ufw`
- [ ] Set default policies:
  - [ ] Deny incoming: `ufw default deny incoming`
  - [ ] Allow outgoing: `ufw default allow outgoing`
- [ ] Allow SSH: `ufw allow 22/tcp`
- [ ] Allow HTTP: `ufw allow 80/tcp`
- [ ] Allow HTTPS: `ufw allow 443/tcp`
- [ ] Enable firewall: `ufw enable`
- [ ] Verify status: `ufw status verbose`

### Nginx Installation
- [ ] Install Nginx: `apt install nginx`
- [ ] Start Nginx: `systemctl start nginx`
- [ ] Enable Nginx: `systemctl enable nginx`
- [ ] Verify: `systemctl status nginx`
- [ ] Test in browser: `http://YOUR_DROPLET_IP` (should show Nginx welcome page)

### SSL Certificate Setup (Optional - requires domain)
If you have a domain name:
- [ ] Point domain DNS A record to droplet IP
- [ ] Wait for DNS propagation (up to 48 hours)
- [ ] Install Certbot: `apt install certbot python3-certbot-nginx`
- [ ] Obtain certificate: `certbot --nginx -d yourdomain.com`
- [ ] Follow prompts (email, agree to terms, redirect HTTP to HTTPS)
- [ ] Verify auto-renewal: `certbot renew --dry-run`

If you don't have a domain:
- [ ] Skip SSL for now (use HTTP)
- [ ] Or generate self-signed certificate for testing

### Application Directory Structure
- [ ] Create directories: `mkdir -p /var/www/appeals-search/{backend,frontend,logs,backups}`
- [ ] Set ownership: `chown -R $USER:$USER /var/www/appeals-search`
- [ ] Verify structure: `ls -la /var/www/appeals-search/`

### Nginx Configuration
- [ ] Copy `config/nginx/appeals-search.conf` to droplet
- [ ] Run deployment script: `sudo ./scripts/deploy_nginx_config.sh`
- [ ] Or manually:
  - [ ] Copy to `/etc/nginx/sites-available/appeals-search`
  - [ ] Update domain name in config
  - [ ] Create symlink: `ln -s /etc/nginx/sites-available/appeals-search /etc/nginx/sites-enabled/`
  - [ ] Remove default site: `rm /etc/nginx/sites-enabled/default`
  - [ ] Test config: `nginx -t`
  - [ ] Reload Nginx: `systemctl reload nginx`

### Verification
- [ ] Run verification script: `./scripts/verify_infrastructure.sh`
- [ ] Or manually verify:
  - [ ] Docker running: `docker ps`
  - [ ] Docker Compose installed: `docker-compose --version`
  - [ ] Nginx running: `systemctl status nginx`
  - [ ] UFW active: `ufw status`
  - [ ] Ports open: 22, 80, 443
  - [ ] Application directories exist
  - [ ] SSL certificate valid (if configured)

**Estimated Time:** 30-45 minutes  
**Cost:** $18/month (covered by DigitalOcean credit)

---

## Post-Setup Tasks

### Environment Configuration
- [ ] Copy `.env` file to droplet: `scp .env appeals@YOUR_DROPLET_IP:/var/www/appeals-search/`
- [ ] Verify environment variables are set correctly
- [ ] Ensure sensitive data is not exposed

### Security Hardening (Recommended)
- [ ] Disable root SSH login: Edit `/etc/ssh/sshd_config`, set `PermitRootLogin no`
- [ ] Disable password authentication: Set `PasswordAuthentication no`
- [ ] Restart SSH: `systemctl restart sshd`
- [ ] Configure fail2ban: `apt install fail2ban`
- [ ] Set up automatic security updates

### Monitoring Setup
- [ ] Install monitoring tools: `apt install htop iotop nethogs`
- [ ] Configure log rotation for application logs
- [ ] Set up disk space alerts
- [ ] Configure backup schedule

### Documentation
- [ ] Document droplet IP address
- [ ] Document database connection details (in secure location)
- [ ] Document SSH key location
- [ ] Document domain name (if applicable)
- [ ] Document SSL certificate expiry date

---

## Verification Commands

Run these commands to verify your setup:

```bash
# Database connection
psql "$DATABASE_URL" -c "SELECT version();"
psql "$DATABASE_URL" -c "SELECT * FROM pg_extension WHERE extname='vector';"

# Docker
docker --version
docker ps
docker-compose --version

# Nginx
nginx -v
systemctl status nginx
curl -I http://localhost

# Firewall
sudo ufw status verbose

# Application directories
ls -la /var/www/appeals-search/

# SSL certificate (if configured)
sudo certbot certificates

# Run automated verification
./scripts/verify_infrastructure.sh
```

---

## Troubleshooting

### Cannot connect to database
- Check connection string format
- Verify database is running in DigitalOcean console
- Check firewall rules in database settings (Trusted Sources)
- Ensure SSL mode is correct (`sslmode=require`)

### Cannot SSH into droplet
- Verify SSH key is correct
- Check firewall allows port 22
- Try password authentication temporarily
- Check droplet is running in DigitalOcean console

### Nginx not accessible
- Check UFW status: `sudo ufw status`
- Verify Nginx is running: `systemctl status nginx`
- Check for port conflicts: `netstat -tulpn | grep :80`
- Review error logs: `tail -f /var/log/nginx/error.log`

### SSL certificate fails
- Verify domain DNS points to droplet IP: `dig yourdomain.com`
- Wait for DNS propagation
- Check Certbot logs: `journalctl -u certbot`
- Ensure ports 80 and 443 are open

### Docker permission denied
- Add user to docker group: `sudo usermod -aG docker $USER`
- Log out and log back in
- Verify: `groups` (should show 'docker')

---

## Next Steps

After completing infrastructure setup:

1. ✅ Task 2.1: Database provisioned and configured
2. ✅ Task 2.2: Droplet provisioned and configured
3. ➡️ Task 3: Implement database schema and migrations
4. ➡️ Task 10: Deploy FastAPI backend
5. ➡️ Task 13: Deploy Next.js frontend

---

## Cost Summary

| Component | Specification | Monthly Cost | Covered by Credit |
|-----------|--------------|--------------|-------------------|
| Managed PostgreSQL | 1GB RAM, 10GB storage | $15 | ✅ Yes |
| Droplet | 2GB RAM, 1 vCPU, 50GB SSD | $18 | ✅ Yes |
| **Total** | | **$33/month** | **~4.5 months coverage** |

**DigitalOcean Credit:** $150  
**Estimated Coverage:** 4.5 months  
**Additional Costs:** None for MVP (OCR processing is one-time)

---

## Support Resources

- [DigitalOcean Documentation](https://docs.digitalocean.com/)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [pgvector Documentation](https://github.com/pgvector/pgvector)
- [Nginx Documentation](https://nginx.org/en/docs/)
- [Let's Encrypt Documentation](https://letsencrypt.org/docs/)
- [Docker Documentation](https://docs.docker.com/)

---

**Last Updated:** 2025-10-25  
**Status:** Ready for implementation
