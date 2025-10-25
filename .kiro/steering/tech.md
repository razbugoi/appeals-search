# Technology Stack

## Core Technologies

### Backend
- **Language**: Python 3.11+
- **Framework**: FastAPI (async REST API with auto-generated OpenAPI docs)
- **Database**: PostgreSQL 15+ with pgvector extension
- **Vector Search**: pgvector with HNSW indexing (cosine similarity)
- **Full-Text Search**: PostgreSQL tsvector with weighted fields and GIN indexes

### Frontend
- **Framework**: Next.js 14+ (React, TypeScript)
- **Styling**: TailwindCSS
- **Deployment**: Static export served by Nginx

### ML/AI Models
- **OCR**: DeepSeek-OCR 3B (MIT license) on Thunder Compute A100 GPU
- **Embeddings**: BGE-base-en-v1.5 (768 dimensions, BAAI)
- **Reranker**: bge-reranker-base (cross-encoder for top-50 → top-15)
- **Topic Classification**: DeepSeek-V3 API (zero-shot with controlled vocabulary)

### Infrastructure
- **Hosting**: DigitalOcean Droplet (2GB RAM, Ubuntu 22.04)
- **Database**: DigitalOcean Managed PostgreSQL (1GB RAM, 10GB storage)
- **GPU Processing**: Thunder Compute A100 ($0.66/hour, batch processing only)
- **Storage**: Dropbox (PDFs + Markdown files)
- **CI/CD**: GitHub Actions

## Key Libraries

```python
# Core dependencies
fastapi>=0.104.0
uvicorn[standard]>=0.24.0
psycopg2-binary>=2.9.9
pgvector>=0.2.3
sentence-transformers>=2.2.2
pydantic>=2.5.0
python-dotenv>=1.0.0

# ML/AI
torch>=2.1.0
transformers>=4.35.0
tiktoken>=0.5.1

# Utilities
httpx>=0.25.0
python-multipart>=0.0.6
```

## Architecture Patterns

### Decoupled Pipeline
- **Offline Processing**: Batch OCR → Chunking → Embedding → Topic Classification
- **Data Layer**: PostgreSQL with pgvector (hybrid storage)
- **Online Serving**: FastAPI backend with hybrid retrieval

### Hybrid Retrieval Pipeline
1. **Multi-Query Expansion**: Generate 6 query variants (3 semantic + 3 keyword-focused)
2. **Parallel Retrieval**: Vector search (pgvector) + Full-text search (tsvector)
3. **RRF Fusion**: Reciprocal Rank Fusion with alpha=0.6 (60% vector, 40% lexical)
4. **Reranking**: Cross-encoder scores top-50 → returns top-15

### Error Handling
- **Retry Logic**: Exponential backoff (3 attempts) for OCR and API calls
- **Circuit Breaker**: Database connection failures trigger circuit breaker pattern
- **Graceful Degradation**: Fallback to lexical-only search if vector search fails

## Common Commands

### Local Development

```bash
# Setup virtual environment
python3.11 -m venv venv
source venv/bin/activate  # On macOS/Linux
pip install -r requirements.txt

# Start local PostgreSQL with pgvector (Docker)
docker-compose up -d postgres

# Run database migrations
python backend/db/migrations.py

# Start FastAPI development server
uvicorn backend.main:app --reload --port 8000

# Start Next.js development server
cd frontend
npm install
npm run dev
```

### Testing

```bash
# Run unit tests
pytest tests/unit/ -v

# Run integration tests
pytest tests/integration/ -v

# Run evaluation
python tests/evaluation/evaluate_retrieval.py

# Check code coverage
pytest --cov=backend --cov-report=html
```

### Batch Processing

```bash
# Process corpus in batches
python scripts/batch_process.py --batch-size 1000

# Validate OCR quality on sample
python scripts/validate_ocr_quality.py --sample-size 30

# Generate validation report
python scripts/generate_validation_report.py --batch-id <uuid>
```

### Deployment

```bash
# Build Docker image
docker build -t appeals-search-backend .

# Deploy to DigitalOcean Droplet
docker-compose -f docker-compose.prod.yml up -d

# Run database migrations on production
python backend/db/migrations.py --env production

# Build and deploy frontend
cd frontend
npm run build
rsync -avz out/ user@droplet:/var/www/appeals-search/
```

### Monitoring

```bash
# View application logs
docker logs -f appeals-search-backend

# Check database connection
psql $DATABASE_URL -c "SELECT 1;"

# View cost tracking
python scripts/view_costs.py --month 2025-10

# Export metrics
curl http://localhost:8000/api/v1/metrics
```

## Database Schema Conventions

- **Primary Keys**: UUID with `gen_random_uuid()` default
- **Timestamps**: `created_at`, `updated_at` with `TIMESTAMPTZ DEFAULT NOW()`
- **Indexes**: Prefix with `idx_` (e.g., `idx_chunks_case_number`)
- **Foreign Keys**: `ON DELETE CASCADE` for dependent data
- **Vector Columns**: `vector(768)` for BGE embeddings with HNSW index
- **Full-Text**: `tsvector` columns with GIN indexes, weighted A/B/C

## Configuration

### Environment Variables

```bash
# Database
DATABASE_URL=postgresql://user:pass@host:5432/appeals_search
DATABASE_POOL_SIZE=20

# APIs
DEEPSEEK_API_KEY=sk-...
OPENAI_API_KEY=sk-...  # If using OpenAI embeddings

# Storage
DROPBOX_ACCESS_TOKEN=...
DROPBOX_PDF_PATH=/appeals-downloader/decisions

# Monitoring
SENTRY_DSN=https://...
LOG_LEVEL=INFO

# Search Configuration
EMBEDDING_MODEL=BAAI/bge-base-en-v1.5
RERANKER_MODEL=BAAI/bge-reranker-base
RRF_ALPHA=0.6
HNSW_EF_SEARCH=80
```

## Performance Targets

- **Search Latency**: p95 < 2 seconds (100 concurrent users)
- **OCR Throughput**: ~200,000 pages/day on A100 GPU
- **Embedding Generation**: ~1000 chunks/minute (batch processing)
- **Database Queries**: <100ms for filtered vector search with HNSW

## Cost Breakdown (MVP)

- **OCR Processing**: $48-63 (one-time, 72-96 hours GPU)
- **Database**: $0 (DigitalOcean credit covers 3-6 months)
- **Hosting**: $0 (DigitalOcean credit)
- **APIs**: <$10 (DeepSeek-V3 topic classification)
- **Total MVP**: <$100
