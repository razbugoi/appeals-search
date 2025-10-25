# DigitalOcean Infrastructure Setup Guide

This guide walks you through provisioning the required DigitalOcean infrastructure for the Appeals Semantic Search System.

## Prerequisites

- DigitalOcean account with $150 credit
- SSH key pair generated on your local machine
- Domain name (optional, for SSL setup)

## Task 2.1: Provision Managed PostgreSQL Database

### Step 1: Create Database Cluster

1. Log in to [DigitalOcean Console](https://cloud.digitalocean.com/)
2. Navigate to **Databases** → **Create Database Cluster**
3. Configure the following settings:
   - **Database Engine**: PostgreSQL
   - **Version**: 15 or higher
   - **Datacenter Region**: Choose closest to your users (e.g., London for UK)
   - **Database Configuration**: 
     - **Plan**: Basic
     - **RAM**: 1 GB
     - **Storage**: 10 GB
   - **Cluster Name**: `appeals-search-db`

4. Click **Create Database Cluster**

### Step 2: Enable pgvector Extension

1. Wait for the database cluster to finish provisioning (2-5 minutes)
2. In the database dashboard, go to **Users & Databases** tab
3. Create a new database:
   - **Database Name**: `appeals_search`
   - Click **Save**
4. Go to **Connection Details** tab
5. Copy the connection string (we'll use this later)
6. Click **Open Console** or use `psql` to connect:

```bash
# Using the connection string from DigitalOcean
psql "postgresql://doadmin:PASSWORD@HOST:PORT/appeals_search?sslmode=require"
```

7. Enable the pgvector extension:

```sql
CREATE EXTENSION IF NOT EXISTS vector;
```

8. Verify the extension is installed:

```sql
\dx
-- Should show 'vector' in the list
```

### Step 3: Configure Connection Pooling

1. In the database dashboard, go to **Settings** tab
2. Scroll to **Connection Pools**
3. Click **Create a Connection Pool**
4. Configure:
   - **Pool Name**: `appeals-search-pool`
   - **Database**: `appeals_search`
   - **Mode**: Transaction (recommended for FastAPI)
   - **Pool Size**: 20
5. Click **Create Pool**
6. Copy the **Connection Pool String** - this is what your application will use

### Step 4: Configure SSL

SSL is enabled by default on DigitalOcean Managed Databases. The connection string includes `sslmode=require`.

1. Download the CA certificate (optional, for additional security):
   - In database dashboard, go to **Connection Details**
   - Download the CA certificate file
   - Save as `ca-certificate.crt` in your project

### Step 5: Note Connection Details

Create a file to store your connection details (DO NOT commit this to git):

```bash
# Create .env file in project root from template
cp .env.example .env

# Edit the .env file with your actual DigitalOcean credentials
# Replace the following placeholders:
# - YOUR_PASSWORD: Your database password from DigitalOcean
# - YOUR_HOST: Your database host from DigitalOcean (e.g., db-postgresql-lon1-12345-do-user-123456-0.b.db.ondigitalocean.com)
```

**Key configuration values:**
- `DATABASE_URL`: Direct connection to PostgreSQL (port 25060)
- `DATABASE_POOL_URL`: Connection through PgBouncer pool (port 25061) - recommended for production
- `DATABASE_POOL_SIZE`: 20 connections (adjust based on load)
- `DATABASE_WRITE_TIMEOUT`: 5 seconds for write operations
- `DATABASE_READ_TIMEOUT`: 10 seconds for read operations

**For local development**, use the local PostgreSQL connection string:
```bash
DATABASE_URL=postgresql://appeals_user:appeals_password@localhost:5432/appeals_search
```

---

## Task 2.2: Provision DigitalOcean Droplet

### Step 1: Create Droplet

1. In DigitalOcean Console, navigate to **Droplets** → **Create Droplet**
2. Configure the following settings:
   - **Image**: Ubuntu 22.04 LTS x64
   - **Plan**: Basic
   - **CPU Options**: Regular (1 vCPU, 2 GB RAM, 50 GB SSD) - $18/month
   - **Datacenter Region**: Same as database (e.g., London)
   - **Authentication**: SSH keys
     - Add your SSH public key (if not already added)
   - **Hostname**: `appeals-search-droplet`
   - **Tags**: `appeals-search`, `production`

3. Click **Create Droplet**
4. Wait for droplet to provision (1-2 minutes)
5. Note the **Public IPv4 address**

### Step 2: Initial SSH Connection

```bash
# SSH into your droplet
ssh root@YOUR_DROPLET_IP

# Update system packages
apt update && apt upgrade -y

# Create a non-root user for security
adduser appeals
usermod -aG sudo appeals

# Copy SSH keys to new user
rsync --archive --chown=appeals:appeals ~/.ssh /home/appeals

# Exit and reconnect as new user
exit
ssh appeals@YOUR_DROPLET_IP
```

### Step 3: Install Docker and Docker Compose

Run the setup script (we'll create this next):

```bash
# Download and run the setup script
curl -o setup_droplet.sh https://raw.githubusercontent.com/YOUR_REPO/main/scripts/setup_droplet.sh
chmod +x setup_droplet.sh
sudo ./setup_droplet.sh
```

Or manually:

```bash
# Install Docker
sudo apt install -y apt-transport-https ca-certificates curl software-properties-common
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io

# Install Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# Add user to docker group
sudo usermod -aG docker $USER
newgrp docker

# Verify installation
docker --version
docker-compose --version
```

### Step 4: Configure Firewall (UFW)

```bash
# Enable UFW
sudo ufw enable

# Allow SSH (port 22)
sudo ufw allow 22/tcp

# Allow HTTP (port 80)
sudo ufw allow 80/tcp

# Allow HTTPS (port 443)
sudo ufw allow 443/tcp

# Check status
sudo ufw status verbose
```

### Step 5: Install Nginx

```bash
# Install Nginx
sudo apt install -y nginx

# Start and enable Nginx
sudo systemctl start nginx
sudo systemctl enable nginx

# Verify Nginx is running
sudo systemctl status nginx

# Test by visiting http://YOUR_DROPLET_IP in browser
# You should see the Nginx welcome page
```

### Step 6: Configure SSL with Let's Encrypt (Certbot)

**Note**: You need a domain name pointing to your droplet's IP address for SSL.

```bash
# Install Certbot
sudo apt install -y certbot python3-certbot-nginx

# Obtain SSL certificate (replace with your domain)
sudo certbot --nginx -d yourdomain.com -d www.yourdomain.com

# Follow the prompts:
# - Enter email address
# - Agree to terms of service
# - Choose whether to redirect HTTP to HTTPS (recommended: yes)

# Verify auto-renewal
sudo certbot renew --dry-run

# Certbot will automatically renew certificates before expiry
```

**If you don't have a domain yet:**

You can skip SSL for now and use HTTP, or use a self-signed certificate for testing:

```bash
# Generate self-signed certificate (for testing only)
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/ssl/private/nginx-selfsigned.key \
  -out /etc/ssl/certs/nginx-selfsigned.crt
```

### Step 7: Create Application Directory Structure

```bash
# Create application directories
sudo mkdir -p /var/www/appeals-search/{backend,frontend,logs,backups}
sudo chown -R $USER:$USER /var/www/appeals-search

# Create environment file
touch /var/www/appeals-search/.env
```

### Step 8: Configure Nginx for Application

We'll create the Nginx configuration in the next step.

---

## Verification Checklist

### Database (Task 2.1)
- [ ] PostgreSQL 15+ cluster created with 1GB RAM, 10GB storage
- [ ] pgvector extension enabled (`\dx` shows vector)
- [ ] Connection pool created with 20 connections
- [ ] SSL connection verified (connection string includes `sslmode=require`)
- [ ] Connection details saved in `.env` file

### Droplet (Task 2.2)
- [ ] Ubuntu 22.04 LTS droplet created with 2GB RAM, 1 vCPU, 50GB SSD
- [ ] SSH access configured with key-based authentication
- [ ] Docker installed and running (`docker --version`)
- [ ] Docker Compose installed (`docker-compose --version`)
- [ ] UFW firewall configured (ports 22, 80, 443 allowed)
- [ ] Nginx installed and running (`systemctl status nginx`)
- [ ] SSL certificate obtained (or self-signed for testing)
- [ ] Application directory structure created

---

## Next Steps

After completing this infrastructure setup:

1. Update `.env` file with all connection details
2. Deploy the backend application (Task 10)
3. Deploy the frontend application (Task 13)
4. Run database migrations (Task 3)
5. Begin corpus processing (Task 8)

---

## Cost Estimate

- **Managed PostgreSQL** (1GB RAM, 10GB storage): $15/month
- **Droplet** (2GB RAM, 1 vCPU, 50GB SSD): $18/month
- **Total**: $33/month (covered by $150 DigitalOcean credit for ~4.5 months)

---

## Troubleshooting

### Cannot connect to database
- Verify the connection string is correct
- Check that your IP is allowed in database firewall settings (DigitalOcean → Databases → Settings → Trusted Sources)
- Ensure pgvector extension is installed

### Cannot SSH into droplet
- Verify SSH key is added to DigitalOcean account
- Check firewall allows port 22
- Try using password authentication temporarily

### Nginx not accessible
- Check UFW status: `sudo ufw status`
- Verify Nginx is running: `sudo systemctl status nginx`
- Check for port conflicts: `sudo netstat -tulpn | grep :80`

### SSL certificate fails
- Ensure domain DNS points to droplet IP
- Wait for DNS propagation (can take up to 48 hours)
- Check Certbot logs: `sudo journalctl -u certbot`
