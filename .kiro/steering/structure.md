# Project Structure

## Repository Organization

```
appeals-semantic-search/
├── backend/                    # FastAPI backend application
│   ├── main.py                # FastAPI app initialization, routes
│   ├── db/                    # Database connection and migrations
│   │   ├── connection.py      # Connection pooling, circuit breaker
│   │   ├── migrations.py      # Alembic migration runner
│   │   └── schema/            # SQL schema files (001_*.sql, 002_*.sql)
│   ├── ocr/                   # OCR processing modules
│   │   ├── deepseek_ocr.py    # DeepSeek-OCR integration
│   │   └── tesseract_ocr.py   # Tesseract fallback (post-MVP)
│   ├── chunking/              # Document chunking
│   │   └── markdown_chunker.py # Markdown-aware text splitting
│   ├── embeddings/            # Embedding generation
│   │   └── bge_embeddings.py  # BGE-base-en-v1.5 wrapper
│   ├── topics/                # Topic classification
│   │   └── classifier.py      # DeepSeek-V3 zero-shot classification
│   ├── search/                # Hybrid search engine
│   │   ├── vector_search.py   # pgvector cosine similarity
│   │   ├── lexical_search.py  # PostgreSQL full-text search
│   │   ├── fusion.py          # RRF fusion algorithm
│   │   └── reranker.py        # Cross-encoder reranking
│   ├── batch/                 # Batch processing orchestration
│   │   └── orchestrator.py    # BatchOrchestrator class
│   └── monitoring/            # Cost tracking and metrics
│       └── cost_tracker.py    # Cost calculation and alerts
├── frontend/                  # Next.js web application
│   ├── app/                   # Next.js 14+ app directory
│   │   ├── page.tsx           # Search interface
│   │   ├── search/            # Search results page
│   │   └── documents/         # Document detail pages
│   ├── components/            # React components
│   │   ├── SearchBar.tsx      # Query input and filters
│   │   ├── ResultCard.tsx     # Search result display
│   │   └── FilterPanel.tsx    # LPA, date, type filters
│   └── lib/                   # Utilities and API client
│       └── api.ts             # Backend API wrapper
├── scripts/                   # Operational scripts
│   ├── batch_process.py       # Process corpus in batches
│   ├── validate_ocr_quality.py # OCR quality validation
│   ├── generate_validation_report.py # Batch reports
│   ├── discover_new_appeals.py # Daily document discovery (post-MVP)
│   ├── daily_update.py        # Daily processing pipeline (post-MVP)
│   └── view_costs.py          # Cost tracking viewer
├── tests/                     # Test suite
│   ├── unit/                  # Unit tests
│   │   ├── test_chunking.py
│   │   ├── test_embeddings.py
│   │   ├── test_fusion.py
│   │   └── test_error_handling.py
│   ├── integration/           # Integration tests
│   │   ├── test_pipeline.py   # End-to-end document processing
│   │   ├── test_search.py     # End-to-end search flow
│   │   └── test_api.py        # API endpoint tests
│   └── evaluation/            # Retrieval quality evaluation
│       ├── queries.json       # Curated evaluation queries
│       └── evaluate_retrieval.py # Recall@10, nDCG@10 metrics
├── docs/                      # Documentation
│   ├── research/              # Research notes and findings
│   │   ├── rag-research-2025-10-24.md
│   │   └── raw/               # Source materials (HTML, PDFs)
│   ├── SETUP.md               # Local development setup
│   ├── DEPLOYMENT.md          # Production deployment guide
│   ├── API.md                 # API documentation
│   ├── OPERATIONS.md          # Operations runbook
│   └── USER_GUIDE.md          # End-user documentation
├── .github/                   # GitHub Actions workflows
│   └── workflows/
│       ├── ci.yml             # Continuous integration
│       └── daily-update.yml   # Daily processing (post-MVP)
├── .kiro/                     # Kiro IDE configuration
│   ├── specs/                 # Feature specifications
│   │   └── appeals-semantic-search/
│   │       ├── requirements.md
│   │       ├── design.md
│   │       └── tasks.md
│   └── steering/              # AI assistant guidance (this folder)
│       ├── product.md
│       ├── tech.md
│       └── structure.md
├── docker-compose.yml         # Local development services
├── docker-compose.prod.yml    # Production deployment
├── Dockerfile                 # Backend container image
├── requirements.txt           # Python dependencies
├── .env.example               # Environment variables template
├── .gitignore                 # Git ignore patterns
├── README.md                  # Project overview
├── project-overview.md        # Detailed project specification
├── mvp-overview.md            # MVP implementation plan
└── CLAUDE.md                  # Claude Code guidance
```

## Key Directories

### `/backend`
Contains all Python backend code. Organized by functional domain (OCR, chunking, embeddings, search, etc.). Each module is self-contained with clear interfaces.

**Conventions:**
- One class per file for major components (e.g., `OCRService`, `ChunkingService`)
- Use dataclasses for data models (e.g., `OCRResult`, `Chunk`, `SearchResult`)
- All database queries in dedicated modules (avoid inline SQL in business logic)
- Error handling with custom exceptions (e.g., `OCRException`, `ProcessingFailedException`)

### `/frontend`
Next.js 14+ application using App Router. TypeScript for type safety.

**Conventions:**
- Server components by default; client components marked with `'use client'`
- API calls in `/lib/api.ts` (centralized backend communication)
- Reusable UI components in `/components`
- TailwindCSS for styling (utility-first approach)

### `/scripts`
Operational scripts for batch processing, validation, and maintenance. Designed to run standalone or via cron/GitHub Actions.

**Conventions:**
- Use argparse for CLI arguments
- Include `--dry-run` flag for safe testing
- Log to stdout (structured JSON for production)
- Exit codes: 0 = success, 1 = failure, 2 = partial success

### `/tests`
Comprehensive test suite with unit, integration, and evaluation tests.

**Conventions:**
- Use pytest framework
- Fixtures in `conftest.py` files
- Mock external services (APIs, database) in unit tests
- Integration tests use Docker Compose test environment
- Evaluation tests compare against curated ground truth

### `/docs`
All project documentation. Keep up-to-date with code changes.

**Conventions:**
- Markdown format for all docs
- Include code examples and command snippets
- Link between related documents
- Update `README.md` when adding new docs

## File Naming Conventions

- **Python modules**: `snake_case.py` (e.g., `markdown_chunker.py`)
- **Python classes**: `PascalCase` (e.g., `ChunkingService`)
- **TypeScript files**: `PascalCase.tsx` for components, `camelCase.ts` for utilities
- **SQL files**: `NNN_description.sql` (e.g., `001_appeal_cases.sql`)
- **Test files**: `test_*.py` (e.g., `test_chunking.py`)
- **Config files**: lowercase with hyphens (e.g., `docker-compose.yml`)

## Data Flow

### Document Processing Pipeline
```
Dropbox PDFs
    ↓
OCR Service (DeepSeek-OCR)
    ↓
Quality Validation
    ↓
Chunking Service (Markdown-aware)
    ↓
Embedding Service (BGE-base-en-v1.5)
    ↓
Topic Classifier (DeepSeek-V3)
    ↓
PostgreSQL (chunks + embeddings + metadata)
```

### Search Query Flow
```
User Query (Web UI)
    ↓
FastAPI Backend
    ↓
Multi-Query Expansion (6 variants)
    ↓
Parallel: Vector Search + Full-Text Search
    ↓
RRF Fusion (top-50)
    ↓
Reranker (top-15)
    ↓
Results with Citations
    ↓
Web UI Display
```

## Database Schema Organization

### Core Tables
- `appeal_cases`: Metadata for each appeal (46 fields from PINS dataset)
- `chunks`: Text chunks with embeddings and full-text vectors
- `embeddings`: Vector embeddings (supports multiple models)
- `topics`: AI-classified policy topics with confidence scores

### Supporting Tables
- `processing_batches`: Batch processing tracking and validation gates
- `feedback`: User feedback (thumbs up/down, issue reports)
- `cost_tracking`: Daily cost monitoring by component

### Indexes
- **Vector**: HNSW index on `embeddings.embedding` (cosine similarity)
- **Full-Text**: GIN index on `chunks.tsv` (weighted tsvector)
- **Metadata**: B-tree indexes on filter columns (LPA, date, type, outcome)

## Configuration Management

### Environment-Specific Config
- **Local Development**: `.env` file (not committed)
- **Production**: Environment variables set on DigitalOcean Droplet
- **CI/CD**: GitHub Secrets

### Secrets Management
- Never commit API keys or credentials
- Use `.env.example` as template
- Rotate keys regularly
- Use read-only database credentials where possible

## Deployment Structure

### DigitalOcean Droplet
```
/var/www/appeals-search/
├── backend/                # Docker container
├── frontend/               # Static files served by Nginx
├── logs/                   # Application logs
└── backups/                # Database backups
```

### Nginx Configuration
- Frontend: Serve static files on port 80/443
- Backend: Reverse proxy to FastAPI on port 8000
- SSL: Let's Encrypt certificates (auto-renewal)

## Monitoring and Logs

### Application Logs
- **Location**: `/var/www/appeals-search/logs/`
- **Format**: Structured JSON (timestamp, level, message, context)
- **Rotation**: Daily, keep 30 days

### Metrics
- **Prometheus**: Exposed at `/metrics` endpoint
- **Grafana**: Dashboard for visualization
- **Alerts**: Email notifications for critical issues

## Version Control

### Branch Strategy
- `main`: Production-ready code
- `develop`: Integration branch for features
- `feature/*`: Feature development branches
- `hotfix/*`: Emergency production fixes

### Commit Conventions
- Use conventional commits: `feat:`, `fix:`, `docs:`, `test:`, `refactor:`
- Reference issue numbers: `feat: add multi-query expansion (#42)`
- Keep commits atomic and focused

## Dependencies Management

### Python
- `requirements.txt`: Pinned versions for reproducibility
- Update dependencies monthly
- Test updates in development before production

### Node.js
- `package.json` with `package-lock.json`
- Use `npm ci` for reproducible installs
- Audit dependencies: `npm audit`
