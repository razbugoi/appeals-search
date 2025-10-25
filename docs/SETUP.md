# Local Development Setup Guide

This guide walks you through setting up the Appeals Semantic Search System for local development.

## Prerequisites

- **Python**: 3.11 or higher
- **Docker**: For running PostgreSQL with pgvector
- **Docker Compose**: For orchestrating local services
- **Node.js**: 18+ (for frontend development)
- **Git**: For version control

## Step 1: Clone the Repository

```bash
git clone <repository-url>
cd appeals-semantic-search
```

## Step 2: Set Up Python Environment

### Create Virtual Environment

```bash
# Create virtual environment
python3.11 -m venv venv

# Activate virtual environment
source venv/bin/activate  # On macOS/Linux
# OR
.\venv\Scripts\activate  # On Windows
```

### Install Python Dependencies

```bash
pip install --upgrade pip
pip install -r requirements.txt
```

## Step 3: Configure Environment Variables

### Create .env File

```bash
# Copy the example environment file
cp .env.example .env
```

### Edit .env for Local Development

Open `.env` in your editor and configure for local development:

```bash
# Database Configuration - Local PostgreSQL
DATABASE_URL=postgresql://appeals_user:appeals_password@localhost:5432/appeals_search
# Leave DATABASE_POOL_URL commented out for local dev
# DATABASE_POOL_URL=postgresql://appeals_user:appeals_password@localhost:5432/appeals_search
DATABASE_POOL_SIZE=20
DATABASE_MAX_OVERFLOW=10
DATABASE_POOL_TIMEOUT=30
DATABASE_WRITE_TIMEOUT=5
DATABASE_READ_TIMEOUT=10

# API Keys (optional for basic development)
# DEEPSEEK_API_KEY=sk-your-deepseek-api-key-here
# OPENAI_API_KEY=sk-your-openai-api-key-here

# Storage Configuration (optional for basic development)
# DROPBOX_ACCESS_TOKEN=your-dropbox-access-token-here
# DROPBOX_PDF_PATH=/appeals-downloader/decisions
# DROPBOX_MARKDOWN_PATH=/appeals-downloader/markdown

# Search Configuration
EMBEDDING_MODEL=BAAI/bge-base-en-v1.5
EMBEDDING_DIMENSIONS=768
RERANKER_MODEL=BAAI/bge-reranker-base
RRF_ALPHA=0.6
HNSW_EF_SEARCH=80

# Application Settings
ENVIRONMENT=development
DEBUG=true
LOG_LEVEL=INFO
```

**Note**: For production deployment, use the DigitalOcean connection strings as shown in `.env.example`.

## Step 4: Start Local PostgreSQL with pgvector

### Using Docker Compose

```bash
# Start PostgreSQL in the background
docker-compose up -d postgres

# Verify PostgreSQL is running
docker-compose ps

# Check logs if needed
docker-compose logs postgres
```

### Verify pgvector Extension

```bash
# Connect to the database
docker-compose exec postgres psql -U appeals_user -d appeals_search

# Check for pgvector extension
\dx

# You should see 'vector' in the list
# If not, create it:
CREATE EXTENSION IF NOT EXISTS vector;

# Exit psql
\q
```

## Step 5: Run Database Migrations

```bash
# Run migrations to create tables and indexes
python backend/db/migrations.py

# Verify tables were created
docker-compose exec postgres psql -U appeals_user -d appeals_search -c "\dt"
```

## Step 6: Start the Backend

### Development Server with Auto-Reload

```bash
# Start FastAPI with uvicorn
uvicorn backend.main:app --reload --port 8000

# The API will be available at:
# - API: http://localhost:8000
# - Swagger Docs: http://localhost:8000/docs
# - ReDoc: http://localhost:8000/redoc
# - Health Check: http://localhost:8000/health
```

### Test the API

```bash
# Health check
curl http://localhost:8000/health

# Expected response:
# {"status": "healthy", "database": "connected"}
```

## Step 7: Set Up Frontend (Optional)

### Install Node.js Dependencies

```bash
cd frontend
npm install
```

### Start Development Server

```bash
npm run dev

# The web UI will be available at:
# http://localhost:3000
```

### Configure API Endpoint

Create `frontend/.env.local`:

```bash
NEXT_PUBLIC_API_URL=http://localhost:8000
```

## Step 8: Load Sample Data (Optional)

### Create Sample Appeal Cases

```bash
# Run the sample data script
python scripts/load_sample_data.py

# This will create a few sample appeal cases for testing
```

## Development Workflow

### Running Tests

```bash
# Run all tests
pytest

# Run unit tests only
pytest tests/unit/ -v

# Run integration tests
pytest tests/integration/ -v

# Run with coverage report
pytest --cov=backend --cov-report=html

# View coverage report
open htmlcov/index.html  # macOS
# OR
xdg-open htmlcov/index.html  # Linux
```

### Code Quality

```bash
# Format code with black
black backend/ tests/

# Lint with flake8
flake8 backend/ tests/

# Type checking with mypy
mypy backend/
```

### Database Management

```bash
# Connect to database
docker-compose exec postgres psql -U appeals_user -d appeals_search

# View all tables
\dt

# Describe a table
\d appeal_cases

# Run a query
SELECT COUNT(*) FROM appeal_cases;

# Exit
\q
```

### Stopping Services

```bash
# Stop all services
docker-compose down

# Stop and remove volumes (WARNING: deletes all data)
docker-compose down -v
```

## Troubleshooting

### PostgreSQL Connection Issues

**Problem**: Cannot connect to database

**Solutions**:
1. Verify PostgreSQL is running: `docker-compose ps`
2. Check logs: `docker-compose logs postgres`
3. Verify connection string in `.env` matches `docker-compose.yml`
4. Ensure port 5432 is not in use by another process

### pgvector Extension Not Found

**Problem**: `ERROR: extension "vector" is not available`

**Solution**:
```bash
# Rebuild the PostgreSQL container with pgvector
docker-compose down
docker-compose up -d --build postgres
```

### Import Errors

**Problem**: `ModuleNotFoundError: No module named 'backend'`

**Solutions**:
1. Ensure virtual environment is activated: `source venv/bin/activate`
2. Install dependencies: `pip install -r requirements.txt`
3. Add project root to PYTHONPATH: `export PYTHONPATH="${PYTHONPATH}:$(pwd)"`

### Port Already in Use

**Problem**: `Address already in use` when starting services

**Solutions**:
```bash
# Find process using port 8000
lsof -i :8000  # macOS/Linux
netstat -ano | findstr :8000  # Windows

# Kill the process or use a different port
uvicorn backend.main:app --reload --port 8001
```

### Docker Compose Issues

**Problem**: `docker-compose: command not found`

**Solution**:
```bash
# Install Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose
```

## Next Steps

- Review [API Documentation](API.md) for endpoint details
- Read [Architecture Overview](../README.md#architecture) to understand the system
- Check [DIGITALOCEAN_SETUP.md](DIGITALOCEAN_SETUP.md) for production deployment
- See [CONTRIBUTING.md](../CONTRIBUTING.md) for development guidelines

## Additional Resources

- [FastAPI Documentation](https://fastapi.tiangolo.com/)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [pgvector Documentation](https://github.com/pgvector/pgvector)
- [Next.js Documentation](https://nextjs.org/docs)
