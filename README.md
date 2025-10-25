# Appeals Semantic Search System

A semantic search system for UK Planning Inspectorate (PINS) appeal decisions that enables planning professionals to search 72,000+ appeal decision letters by meaning and context.

## Features

- **Semantic Search**: Natural language queries using BGE embeddings
- **Hybrid Retrieval**: Combines vector similarity with full-text search
- **Multi-Query Expansion**: Generates 6 query variants for improved recall
- **Reranking**: Cross-encoder refinement for top results
- **Rich Filtering**: Filter by LPA, date range, appeal type, outcome, and topics
- **Full Citations**: Paragraph-level links to source PDFs

## Technology Stack

- **Backend**: Python 3.11+, FastAPI
- **Database**: PostgreSQL 15+ with pgvector extension
- **ML Models**: BGE-base-en-v1.5 (embeddings), bge-reranker-base (reranking)
- **OCR**: DeepSeek-OCR 3B on Thunder Compute A100 GPU
- **Frontend**: Next.js 14+ with TypeScript and TailwindCSS
- **Infrastructure**: DigitalOcean (Droplet + Managed PostgreSQL)

## Quick Start

### Prerequisites

- Python 3.11+
- Docker and Docker Compose
- Node.js 18+ (for frontend)

### Local Development Setup

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd appeals-semantic-search
   ```

2. **Set up Python environment**
   ```bash
   python3.11 -m venv venv
   source venv/bin/activate  # On macOS/Linux
   pip install -r requirements.txt
   ```

3. **Configure environment variables**
   ```bash
   cp .env.example .env
   # Edit .env with your configuration
   # For local development, use the local PostgreSQL connection:
   # DATABASE_URL=postgresql://appeals_user:appeals_password@localhost:5432/appeals_search
   ```

4. **Start local PostgreSQL with pgvector**
   ```bash
   docker-compose up -d postgres
   ```

5. **Run database migrations**
   ```bash
   python backend/db/migrations.py
   ```

6. **Start the backend**
   ```bash
   uvicorn backend.main:app --reload --port 8000
   ```

7. **Access the API**
   - API: http://localhost:8000
   - Swagger Docs: http://localhost:8000/docs
   - Health Check: http://localhost:8000/health

### Frontend Setup

```bash
cd frontend
npm install
npm run dev
```

Access the web UI at http://localhost:3000

## Project Structure

```
appeals-semantic-search/
├── backend/              # FastAPI backend
│   ├── db/              # Database connection and migrations
│   ├── ocr/             # OCR processing
│   ├── chunking/        # Document chunking
│   ├── embeddings/      # Embedding generation
│   ├── topics/          # Topic classification
│   ├── search/          # Hybrid search engine
│   ├── batch/           # Batch processing
│   └── monitoring/      # Cost tracking and metrics
├── frontend/            # Next.js web application
├── scripts/             # Operational scripts
├── tests/               # Test suite
│   ├── unit/           # Unit tests
│   ├── integration/    # Integration tests
│   └── evaluation/     # Retrieval quality evaluation
├── docs/               # Documentation
└── .kiro/              # Kiro IDE configuration
    └── specs/          # Feature specifications
```

## Testing

```bash
# Run all tests
pytest

# Run unit tests only
pytest tests/unit/ -v

# Run integration tests
pytest tests/integration/ -v

# Run with coverage
pytest --cov=backend --cov-report=html
```

## Documentation

- [Setup Guide](docs/SETUP.md)
- [Deployment Guide](docs/DEPLOYMENT.md)
- [Infrastructure Setup](docs/DIGITALOCEAN_SETUP.md) - DigitalOcean provisioning guide
- [Infrastructure Quick Start](docs/INFRASTRUCTURE_QUICK_START.md) - Condensed setup steps
- [Infrastructure Checklist](docs/INFRASTRUCTURE_CHECKLIST.md) - Step-by-step checklist
- [API Documentation](docs/API.md)
- [Operations Runbook](docs/OPERATIONS.md)
- [User Guide](docs/USER_GUIDE.md)

## Architecture

The system follows a decoupled pipeline architecture:

1. **Offline Processing**: Batch OCR → Chunking → Embedding → Topic Classification
2. **Data Layer**: PostgreSQL with pgvector for hybrid storage
3. **Online Search**: FastAPI backend with hybrid retrieval and reranking

See [Design Document](.kiro/specs/appeals-semantic-search/design.md) for details.

## License

This project processes UK Planning Inspectorate data under the Open Government Licence.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for development guidelines.
