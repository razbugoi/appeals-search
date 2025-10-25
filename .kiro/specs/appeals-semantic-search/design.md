# Design Document

## Overview

The Appeals Semantic Search System is a hybrid retrieval system that enables semantic search over 72,000+ UK Planning Inspectorate appeal decisions. **The MVP scope includes processing the full 72,000 document corpus** with incremental validation gates to ensure quality throughout. The architecture follows a decoupled, pipeline-based approach with three main stages:

1. **Offline Processing Pipeline**: Batch OCR, chunking, embedding generation, and topic classification
2. **Data Layer**: PostgreSQL with pgvector for hybrid storage (structured metadata + vector embeddings)
3. **Online Search Service**: FastAPI backend serving hybrid retrieval with reranking

The system prioritizes cost-effectiveness, quality validation, and incremental processing. The MVP scope includes processing the full 72,000 document corpus. It leverages open-source models (DeepSeek-OCR, BGE embeddings) and DigitalOcean infrastructure ($150 credit) to achieve an MVP budget of $48-63 for OCR processing plus managed database hosting.

## Architecture

### High-Level System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     OFFLINE PROCESSING PIPELINE                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                   │
│  Dropbox PDFs (72k)                                              │
│       ↓                                                           │
│  ┌──────────────────┐      ┌──────────────────┐                │
│  │  OCR Service     │      │  Fallback OCR    │                │
│  │  (DeepSeek-OCR)  │─────→│  (Tesseract)     │                │
│  │  Thunder A100    │      │  if needed       │                │
│  └────────┬─────────┘      └──────────────────┘                │
│           ↓                                                       │
│  ┌──────────────────┐                                            │
│  │  Quality Check   │                                            │
│  │  & Validation    │                                            │
│  └────────┬─────────┘                                            │
│           ↓                                                       │
│  ┌──────────────────┐      ┌──────────────────┐                │
│  │  Chunking        │      │  Topic           │                │
│  │  Service         │      │  Classifier      │                │
│  │  (Markdown-aware)│      │  (DeepSeek-V3)   │                │
│  └────────┬─────────┘      └────────┬─────────┘                │
│           ↓                          ↓                            │
│  ┌──────────────────┐      ┌──────────────────┐                │
│  │  Embedding       │      │  Metadata        │                │
│  │  Service         │      │  Extractor       │                │
│  │  (BGE-base)      │      │                  │                │
│  └────────┬─────────┘      └────────┬─────────┘                │
│           ↓                          ↓                            │
└───────────┼──────────────────────────┼───────────────────────────┘
            │                          │
            ↓                          ↓
┌─────────────────────────────────────────────────────────────────┐
│                         DATA LAYER                               │
├─────────────────────────────────────────────────────────────────┤
│                                                                   │
│  PostgreSQL (DigitalOcean Managed Database)                     │
│                                                                   │
│  ┌──────────────────┐      ┌──────────────────┐                │
│  │  Metadata Store  │      │  Vector Store    │                │
│  │  - appeal_cases  │      │  - chunks        │                │
│  │  - processing    │      │  - embeddings    │                │
│  │  - topics        │      │  - pgvector      │                │
│  │  - feedback      │      │  - HNSW index    │                │
│  └──────────────────┘      └──────────────────┘                │
│                                                                   │
│  ┌──────────────────┐                                            │
│  │  Full-Text Index │                                            │
│  │  - tsvector      │                                            │
│  │  - ts_rank       │                                            │
│  └──────────────────┘                                            │
│                                                                   │
└───────────────────────────┬─────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────────┐
│                    ONLINE SEARCH SERVICE                         │
├─────────────────────────────────────────────────────────────────┤
│                                                                   │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │                    FastAPI Backend                        │  │
│  │                                                            │  │
│  │  ┌────────────┐  ┌────────────┐  ┌────────────┐         │  │
│  │  │  Query     │  │  Vector    │  │  Full-Text │         │  │
│  │  │  Embedding │  │  Search    │  │  Search    │         │  │
│  │  └─────┬──────┘  └─────┬──────┘  └─────┬──────┘         │  │
│  │        │               │               │                  │  │
│  │        └───────────────┼───────────────┘                  │  │
│  │                        ↓                                   │  │
│  │                ┌────────────────┐                         │  │
│  │                │  RRF Fusion    │                         │  │
│  │                └───────┬────────┘                         │  │
│  │                        ↓                                   │  │
│  │                ┌────────────────┐                         │  │
│  │                │  Reranker      │                         │  │
│  │                │  (bge-reranker)│                         │  │
│  │                └───────┬────────┘                         │  │
│  │                        ↓                                   │  │
│  │                ┌────────────────┐                         │  │
│  │                │  Results       │                         │  │
│  │                │  Formatter     │                         │  │
│  │                └────────────────┘                         │  │
│  └──────────────────────────────────────────────────────────┘  │
│                                                                   │
└───────────────────────────┬─────────────────────────────────────┘
                            ↓
                    ┌───────────────┐
                    │  Web UI       │
                    │  (Next.js)    │
                    └───────────────┘
```

### Component Interaction Flow

**Document Processing Flow:**
1. Batch orchestrator selects documents from Dropbox
2. OCR service processes PDF → Markdown (with quality scoring)
3. Quality validator checks thresholds; triggers fallback if needed
4. Chunking service splits Markdown into semantic chunks
5. Embedding service generates vectors for each chunk
6. Topic classifier assigns policy area tags
7. Metadata extractor parses structured fields
8. All data persisted to PostgreSQL with versioning

**Search Query Flow:**
1. User submits query via Web UI
2. FastAPI receives request, applies filters
3. Query embedding generated using BGE-base
4. Parallel execution: vector search (pgvector) + full-text search (tsvector)
5. RRF fusion combines top-100 from each method
6. Reranker refines to top-10 using cross-encoder
7. Results formatted with citations, metadata, and links
8. Response returned to Web UI

## Components and Interfaces

### 1. OCR Service

**Responsibility:** Convert PDF documents to Markdown with quality scoring

**Technology:**
- Primary: DeepSeek-OCR 3B (MIT license)
- Fallback: Tesseract OCR
- Infrastructure: Thunder Compute A100 GPU ($0.66/hour)

**Interface:**
```python
class OCRService:
    def process_document(self, pdf_path: str) -> OCRResult:
        """
        Process a PDF document through OCR.
        
        Args:
            pdf_path: Path to PDF in Dropbox
            
        Returns:
            OCRResult containing:
            - markdown_content: str
            - quality_score: float (0-1)
            - page_count: int
            - processing_time: float
            - ocr_engine: str ("deepseek" or "tesseract")
        """
        pass
    
    def validate_quality(self, result: OCRResult) -> bool:
        """Check if quality meets thresholds (95% typed, 80% scanned)"""
        pass
```

**Key Design Decisions:**
- Batch processing to minimize GPU costs (process 1000-5000 docs per session, ~15-20 sessions for full 72k corpus)
- Quality scoring based on confidence metrics from OCR engine
- Automatic fallback to Tesseract if DeepSeek fails or produces low quality
- Retry logic: 3 attempts with exponential backoff
- Store both PDF and Markdown in Dropbox with consistent naming
- Estimated total OCR time: 72-144 hours GPU time ($48-95 total cost) for full corpus



### 2. Chunking Service

**Responsibility:** Split Markdown documents into semantically meaningful chunks

**Technology:**
- Custom Markdown-aware splitter
- LangChain RecursiveCharacterTextSplitter as fallback

**Interface:**
```python
class ChunkingService:
    def chunk_document(
        self, 
        markdown: str, 
        case_number: str,
        metadata: dict
    ) -> List[Chunk]:
        """
        Split document into chunks respecting structure.
        
        Args:
            markdown: Markdown content from OCR
            case_number: Appeal case reference
            metadata: Document metadata for context
            
        Returns:
            List of Chunk objects containing:
            - chunk_id: str (UUID)
            - text: str (200-500 tokens)
            - case_number: str
            - page_number: int
            - paragraph_number: int
            - section_heading: str
            - char_offset: int
            - metadata: dict
        """
        pass
```

**Key Design Decisions:**
- Respect Markdown structure: split on headers (##, ###), then paragraphs
- Target chunk size: 200-500 tokens (measured with tiktoken)
- Overlap: 50 tokens between consecutive chunks for context continuity
- Preserve section headings in chunk metadata for context
- Generate citation anchors: `{case_number}:page{page_num}:para{para_num}`
- Handle tables: keep tables intact if <500 tokens, otherwise split by rows
- Character offsets stored for precise PDF linking

### 3. Embedding Service

**Responsibility:** Generate vector embeddings for text chunks and queries

**Technology:**
- Model: OpenAI text-embedding-3-large
- Dimension: 3072 (can be reduced to 1536 or 768 if needed)
- Inference: OpenAI API

**Interface:**
```python
class EmbeddingService:
    def __init__(self, api_key: str):
        self.client = OpenAI(api_key=api_key)
        self.model = "text-embedding-3-large"
        self.dimensions = 3072  # Can be configured to 1536 or 768
    
    def embed_chunks(self, chunks: List[str]) -> np.ndarray:
        """
        Generate embeddings for multiple chunks (batch processing).
        
        Args:
            chunks: List of text chunks (max 2048 per batch)
            
        Returns:
            numpy array of shape (n_chunks, 3072)
        """
        pass
    
    def embed_query(self, query: str) -> np.ndarray:
        """
        Generate embedding for search query.
        
        Returns:
            numpy array of shape (3072,)
        """
        pass
```

**Key Design Decisions:**
- Batch embedding generation (up to 2048 chunks per API call) for efficiency
- Use 3072 dimensions for maximum quality (can reduce to 1536 or 768 for cost/performance)
- Normalize embeddings to unit length for cosine similarity
- Leverage existing OpenAI credits
- No local model management required (API-based)
- Retry logic for API failures with exponential backoff
- Rate limiting: respect OpenAI API limits (3000 RPM for tier 1)

### 4. Topic Classifier

**Responsibility:** Assign policy area topics to appeal decisions

**Technology:**
- Model: DeepSeek-V3 API
- Method: Zero-shot classification with controlled vocabulary

**Interface:**
```python
class TopicClassifier:
    CONTROLLED_VOCABULARY = [
        "Green Belt",
        "Grey Belt",
        "Heritage Assets",
        "Design and Appearance",
        "Highways and Access",
        "Residential Amenity",
        "Ecology and Biodiversity",
        "Flood Risk",
        "Economic Development",
        "Agricultural Land",
        "Noise and Pollution"
    ]
    
    def classify_document(
        self, 
        text: str, 
        max_topics: int = 10
    ) -> List[TopicScore]:
        """
        Classify document into policy topics.
        
        Args:
            text: Full document text or summary
            max_topics: Maximum topics to return
            
        Returns:
            List of TopicScore objects:
            - topic: str
            - confidence: float (0-1)
            - ai_generated: bool (always True)
        """
        pass
```

**Key Design Decisions:**
- Controlled vocabulary of ~20-30 planning policy topics
- Zero-shot prompting: "Identify which of these topics are discussed: ..."
- Process full document text (or first 4000 tokens if too long)
- Store confidence scores for transparency
- Label as "AI-generated" in database and UI
- Batch API calls to reduce costs
- Fallback: skip topic classification if API fails (non-critical feature)

### 5. Search Engine

**Responsibility:** Execute hybrid retrieval combining vector and lexical search

**Technology:**
- Vector search: pgvector with HNSW index (3072 dimensions)
- Lexical search: PostgreSQL full-text search (tsvector, ts_rank)
- Fusion: Reciprocal Rank Fusion (RRF)
- Reranking: bge-reranker-base cross-encoder

**Interface:**
```python
class SearchEngine:
    def search(
        self,
        query: str,
        filters: SearchFilters,
        top_k: int = 10
    ) -> SearchResults:
        """
        Execute hybrid search with reranking.
        
        Args:
            query: User search query
            filters: LPA, date range, appeal type, outcome, topics
            top_k: Number of results to return
            
        Returns:
            SearchResults containing:
            - results: List[SearchResult]
            - total_count: int
            - query_time: float
            - debug_info: dict (scores, fusion details)
        """
        pass
    
    def _vector_search(self, query_embedding, filters, k=100):
        """pgvector cosine similarity search"""
        pass
    
    def _lexical_search(self, query, filters, k=100):
        """PostgreSQL full-text search"""
        pass
    
    def _rrf_fusion(self, vector_results, lexical_results):
        """Reciprocal Rank Fusion"""
        pass
    
    def _rerank(self, query, candidates, top_k):
        """Cross-encoder reranking"""
        pass
```

**Key Design Decisions:**
- Parallel execution of vector and lexical search
- RRF formula: `score = sum(1 / (k + rank_i))` where k=60
- Retrieve top-100 from each method before fusion
- Reranker processes top-100 fused results → top-10 final
- Apply filters (LPA, date, type, outcome) before search execution
- HNSW index parameters: m=16, ef_construction=64, ef_search=100
- Cache query embeddings for repeated queries (optional optimization)



### 6. Batch Processing Orchestrator

**Responsibility:** Manage incremental corpus processing with validation gates

**Interface:**
```python
class BatchOrchestrator:
    def process_corpus(
        self,
        batch_size: int = 1000,
        validation_gates: List[int] = [1000, 10000, 20000]
    ):
        """
        Process full corpus in batches with validation checkpoints.
        
        Args:
            batch_size: Documents per batch
            validation_gates: Document counts requiring manual approval
        """
        pass
    
    def generate_validation_report(self, batch_id: str) -> ValidationReport:
        """
        Generate quality report for batch validation.
        
        Returns:
            ValidationReport containing:
            - ocr_quality_distribution: dict
            - processing_success_rate: float
            - embedding_success_rate: float
            - sample_results: List[dict]
            - cost_summary: dict
        """
        pass
```

**Key Design Decisions:**
- Group documents by year or LPA for logical batches
- First batch (1000 docs) requires manual approval before proceeding to validate pipeline
- Validation gates at 1000, 10000, 20000, 40000, 60000, 72000 documents
- Track processing state in database (pending, in-progress, completed, failed)
- Generate detailed reports at each gate with quality metrics
- Pause processing if quality drops below thresholds
- Support parameter adjustment between batches (e.g., chunk size, OCR settings)
- Full corpus processing is MVP scope (not a subset)

### 7. API Layer (FastAPI)

**Responsibility:** Expose REST API for search and system management

**Endpoints:**
```python
# Search
POST /api/v1/search
    Request: {query, filters, page, page_size}
    Response: {results, total, page, query_time}

# Document retrieval
GET /api/v1/documents/{case_number}
    Response: {metadata, pdf_url, markdown_url, topics, chunks}

# Feedback
POST /api/v1/feedback
    Request: {query, result_id, rating, comment}
    Response: {feedback_id, status}

# System monitoring
GET /api/v1/metrics
    Response: {query_volume, avg_latency, error_rate, costs}

# Batch processing
POST /api/v1/batches/start
GET /api/v1/batches/{batch_id}/status
POST /api/v1/batches/{batch_id}/approve
```

**Key Design Decisions:**
- OpenAPI/Swagger auto-documentation
- API key authentication (header: X-API-Key)
- Rate limiting: 60 requests/minute per API key
- CORS enabled for web UI
- Async endpoints for long-running operations
- Structured error responses with codes and messages
- Request/response logging for debugging

## Data Models

### Database Schema

**appeal_cases** (Metadata Store)
```sql
CREATE TABLE appeal_cases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_number VARCHAR(50) UNIQUE NOT NULL,
    decision_date DATE,
    lpa VARCHAR(200),
    appeal_type VARCHAR(100),
    decision_outcome VARCHAR(50),
    site_address TEXT,
    description TEXT,
    -- 40+ additional metadata fields from existing dataset
    pdf_path VARCHAR(500),
    markdown_path VARCHAR(500),
    ocr_quality_score FLOAT,
    ocr_engine VARCHAR(20),
    processing_status VARCHAR(20),
    processed_at TIMESTAMP,
    version INT DEFAULT 1,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_case_number ON appeal_cases(case_number);
CREATE INDEX idx_decision_date ON appeal_cases(decision_date);
CREATE INDEX idx_lpa ON appeal_cases(lpa);
CREATE INDEX idx_appeal_type ON appeal_cases(appeal_type);
CREATE INDEX idx_decision_outcome ON appeal_cases(decision_outcome);
```

**chunks** (Vector Store)
```sql
CREATE TABLE chunks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES appeal_cases(id) ON DELETE CASCADE,
    case_number VARCHAR(50) NOT NULL,
    chunk_index INT NOT NULL,
    text TEXT NOT NULL,
    page_number INT,
    paragraph_number INT,
    section_heading VARCHAR(500),
    char_offset INT,
    token_count INT,
    embedding vector(3072),  -- OpenAI text-embedding-3-large dimensions
    text_search tsvector,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_chunks_case_id ON chunks(case_id);
CREATE INDEX idx_chunks_case_number ON chunks(case_number);
CREATE INDEX idx_chunks_embedding ON chunks USING hnsw (embedding vector_cosine_ops)
    WITH (m = 16, ef_construction = 64);
CREATE INDEX idx_chunks_text_search ON chunks USING gin(text_search);
```

**topics** (Topic Classifications)
```sql
CREATE TABLE topics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES appeal_cases(id) ON DELETE CASCADE,
    topic VARCHAR(100) NOT NULL,
    confidence FLOAT NOT NULL,
    ai_generated BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_topics_case_id ON topics(case_id);
CREATE INDEX idx_topics_topic ON topics(topic);
```

**feedback** (User Feedback)
```sql
CREATE TABLE feedback (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    query TEXT NOT NULL,
    result_id UUID REFERENCES chunks(id),
    rating VARCHAR(20) NOT NULL, -- 'thumbs_up', 'thumbs_down'
    comment TEXT,
    user_id VARCHAR(100),
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_feedback_query ON feedback(query);
CREATE INDEX idx_feedback_rating ON feedback(rating);
CREATE INDEX idx_feedback_created_at ON feedback(created_at);
```

**processing_batches** (Batch Tracking)
```sql
CREATE TABLE processing_batches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    batch_number INT NOT NULL,
    start_document INT NOT NULL,
    end_document INT NOT NULL,
    status VARCHAR(20) NOT NULL, -- 'pending', 'in_progress', 'completed', 'failed'
    documents_processed INT DEFAULT 0,
    documents_failed INT DEFAULT 0,
    avg_ocr_quality FLOAT,
    total_cost DECIMAL(10,2),
    started_at TIMESTAMP,
    completed_at TIMESTAMP,
    approved_by VARCHAR(100),
    approved_at TIMESTAMP
);
```

**cost_tracking** (Cost Monitoring)
```sql
CREATE TABLE cost_tracking (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    date DATE NOT NULL,
    component VARCHAR(50) NOT NULL, -- 'ocr', 'embeddings', 'api', 'storage', 'compute'
    usage_amount FLOAT,
    cost DECIMAL(10,2),
    details JSONB,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_cost_date ON cost_tracking(date);
CREATE INDEX idx_cost_component ON cost_tracking(component);
```

### Object Models

**OCRResult**
```python
@dataclass
class OCRResult:
    markdown_content: str
    quality_score: float
    page_count: int
    processing_time: float
    ocr_engine: str  # "deepseek" or "tesseract"
    confidence_by_page: List[float]
```

**Chunk**
```python
@dataclass
class Chunk:
    chunk_id: str
    case_id: str
    case_number: str
    chunk_index: int
    text: str
    page_number: int
    paragraph_number: int
    section_heading: str
    char_offset: int
    token_count: int
    embedding: Optional[np.ndarray] = None
```

**SearchResult**
```python
@dataclass
class SearchResult:
    chunk_id: str
    case_number: str
    text: str
    relevance_score: float
    citation_anchor: str  # "APP/X1234/Y/12/3456789:page5:para3"
    metadata: dict  # LPA, date, type, outcome
    pdf_url: str
    page_number: int
    paragraph_number: int
    section_heading: str
```

**SearchFilters**
```python
@dataclass
class SearchFilters:
    lpa: Optional[List[str]] = None
    date_from: Optional[date] = None
    date_to: Optional[date] = None
    appeal_types: Optional[List[str]] = None
    decision_outcomes: Optional[List[str]] = None
    topics: Optional[List[str]] = None
```



## Error Handling

### OCR Processing Errors

**Strategy:** Retry with exponential backoff, fallback to Tesseract, continue processing

```python
def process_with_retry(pdf_path: str, max_retries: int = 3) -> OCRResult:
    for attempt in range(max_retries):
        try:
            result = deepseek_ocr.process(pdf_path)
            if result.quality_score >= QUALITY_THRESHOLD:
                return result
            else:
                logger.warning(f"Low quality score: {result.quality_score}")
        except OCRException as e:
            logger.error(f"Attempt {attempt + 1} failed: {e}")
            time.sleep(2 ** attempt)  # Exponential backoff
    
    # Fallback to Tesseract
    logger.info("Falling back to Tesseract OCR")
    try:
        return tesseract_ocr.process(pdf_path)
    except Exception as e:
        logger.error(f"Tesseract also failed: {e}")
        raise ProcessingFailedException(pdf_path)
```

**Error Types:**
- `OCRException`: OCR engine failure (GPU timeout, model error)
- `CorruptedPDFException`: PDF cannot be read
- `QualityThresholdException`: OCR quality below acceptable level
- `ProcessingFailedException`: All retry attempts exhausted

**Handling:**
- Log all errors with document identifier and context
- Mark document as `failed` in database with error details
- Continue processing next document in batch
- Generate error summary in batch report
- Alert administrator if error rate exceeds 5%

### Database Errors

**Strategy:** Circuit breaker pattern to prevent cascading failures

```python
class CircuitBreaker:
    def __init__(self, failure_threshold: int = 5, timeout: int = 60):
        self.failure_count = 0
        self.failure_threshold = failure_threshold
        self.timeout = timeout
        self.last_failure_time = None
        self.state = "closed"  # closed, open, half_open
    
    def call(self, func, *args, **kwargs):
        if self.state == "open":
            if time.time() - self.last_failure_time > self.timeout:
                self.state = "half_open"
            else:
                raise CircuitBreakerOpenException()
        
        try:
            result = func(*args, **kwargs)
            if self.state == "half_open":
                self.state = "closed"
                self.failure_count = 0
            return result
        except DatabaseException as e:
            self.failure_count += 1
            self.last_failure_time = time.time()
            if self.failure_count >= self.failure_threshold:
                self.state = "open"
                alert_administrator("Database circuit breaker opened")
            raise
```

**Error Types:**
- `ConnectionException`: Cannot connect to database
- `TimeoutException`: Query exceeds timeout threshold
- `IntegrityException`: Constraint violation (duplicate keys, etc.)

**Handling:**
- Implement connection pooling with health checks
- Set query timeouts (5 seconds for writes, 10 seconds for complex reads)
- Retry transient errors (connection issues) up to 3 times
- Open circuit breaker after 5 consecutive failures
- Alert administrator when circuit opens
- Graceful degradation: serve cached results if database unavailable

### API Errors (OpenAI & DeepSeek)

**Strategy:** Graceful degradation with retry logic

**Embedding API Errors:**
```python
def embed_with_retry(texts: List[str], max_retries: int = 3) -> np.ndarray:
    for attempt in range(max_retries):
        try:
            return openai_client.embeddings.create(
                model="text-embedding-3-large",
                input=texts,
                dimensions=3072
            )
        except RateLimitException as e:
            logger.warning(f"Rate limit hit, attempt {attempt + 1}")
            time.sleep(2 ** attempt)  # Exponential backoff
        except APIException as e:
            logger.error(f"Embedding API failed: {e}")
            time.sleep(2 ** attempt)
    raise EmbeddingFailedException("All retry attempts exhausted")
```

**Topic Classification API Errors:**
```python
def classify_with_fallback(text: str) -> List[TopicScore]:
    try:
        return deepseek_api.classify(text)
    except APIException as e:
        logger.warning(f"Topic classification failed: {e}")
        return []  # Empty topics list, continue processing
    except RateLimitException as e:
        logger.warning("Rate limit hit, queuing for retry")
        queue_for_retry(text)
        return []
```

**Error Types:**
- `APIException`: API request failed (network, server error)
- `RateLimitException`: API rate limit exceeded
- `AuthenticationException`: Invalid API key
- `EmbeddingFailedException`: Embedding generation failed after retries

**Handling:**
- Embedding failures are critical: retry 3 times, then fail document processing
- Topic classification is non-critical: skip on failure
- Queue failed classifications for retry during off-peak hours
- Track API error rate and costs in monitoring dashboard
- Alert if error rate exceeds 10%
- Implement exponential backoff for rate limits
- Monitor OpenAI credit usage and alert at 80% threshold

### Search Query Errors

**Strategy:** Return partial results with error message

```python
def search_with_fallback(query: str, filters: SearchFilters) -> SearchResults:
    try:
        # Try hybrid search
        return hybrid_search(query, filters)
    except VectorSearchException as e:
        logger.error(f"Vector search failed: {e}")
        # Fallback to lexical search only
        return lexical_search_only(query, filters)
    except Exception as e:
        logger.error(f"Search failed completely: {e}")
        return SearchResults(
            results=[],
            error="Search temporarily unavailable",
            total_count=0
        )
```

**Error Types:**
- `VectorSearchException`: pgvector query failed
- `EmbeddingException`: Cannot generate query embedding
- `InvalidQueryException`: Malformed query

**Handling:**
- Fallback to lexical-only search if vector search fails
- Return empty results with error message if all methods fail
- Log query and error for debugging
- Track error rate in monitoring dashboard

## Testing Strategy

### Unit Tests

**Coverage Target:** 80% code coverage

**Key Test Areas:**
1. **Chunking Logic**
   - Test Markdown parsing and structure preservation
   - Test chunk size constraints (200-500 tokens)
   - Test overlap calculation (50 tokens)
   - Test citation anchor generation
   - Test edge cases (very short documents, documents without structure)

2. **Embedding Generation**
   - Test batch embedding (multiple chunks)
   - Test query embedding
   - Test embedding normalization
   - Test dimension validation (3072)
   - Test API retry logic and error handling

3. **Search Ranking**
   - Test RRF fusion algorithm
   - Test score normalization
   - Test filter application
   - Test pagination logic

4. **Error Handling**
   - Test retry logic with mocked failures
   - Test circuit breaker state transitions
   - Test fallback mechanisms

**Example Test:**
```python
def test_chunking_respects_token_limits():
    markdown = load_test_document("long_appeal.md")
    chunks = chunking_service.chunk_document(markdown, "APP/TEST/123")
    
    for chunk in chunks:
        assert 200 <= chunk.token_count <= 500
        assert chunk.citation_anchor.startswith("APP/TEST/123:")
```

### Integration Tests

**Key Test Scenarios:**
1. **End-to-End Document Processing**
   - Upload PDF → OCR → Chunking → Embedding → Database storage
   - Verify all data persisted correctly
   - Verify citation anchors link to correct locations

2. **End-to-End Search**
   - Submit query → Embedding → Hybrid search → Reranking → Results
   - Verify results contain expected fields
   - Verify filters work correctly
   - Verify pagination works

3. **Batch Processing**
   - Process small batch (10 documents)
   - Verify validation report generation
   - Verify error handling for failed documents

4. **API Endpoints**
   - Test all REST endpoints
   - Test authentication and rate limiting
   - Test error responses

**Example Test:**
```python
def test_end_to_end_search():
    # Setup: Process test documents
    process_test_corpus(["appeal1.pdf", "appeal2.pdf", "appeal3.pdf"])
    
    # Execute search
    response = client.post("/api/v1/search", json={
        "query": "Green Belt development",
        "filters": {"lpa": ["Oxford City Council"]},
        "page": 1,
        "page_size": 10
    })
    
    # Verify
    assert response.status_code == 200
    results = response.json()
    assert len(results["results"]) > 0
    assert all(r["metadata"]["lpa"] == "Oxford City Council" for r in results["results"])
    assert results["query_time"] < 2.0
```

### Performance Tests

**Load Testing:**
- Tool: Locust or Apache JMeter
- Scenario: 100 concurrent users submitting queries
- Target: p95 latency < 2 seconds
- Duration: 10 minutes sustained load

**Scalability Testing:**
- Test with 100K, 500K, 1M, 2M chunks
- Measure query latency at each scale
- Verify HNSW index performance
- Identify bottlenecks

**Example Load Test:**
```python
from locust import HttpUser, task, between

class SearchUser(HttpUser):
    wait_time = between(1, 3)
    
    @task
    def search_appeals(self):
        self.client.post("/api/v1/search", json={
            "query": random.choice(TEST_QUERIES),
            "filters": {},
            "page": 1,
            "page_size": 10
        })
```

### Evaluation Tests

**Retrieval Quality:**
- Maintain evaluation dataset: 50+ queries with expert-annotated relevant results
- Measure Recall@10 and nDCG@10 after each major change
- Target: Recall@10 ≥ 0.8, nDCG@10 ≥ 0.75

**OCR Quality:**
- Gold standard dataset: 20-30 manually verified documents
- Measure character-level accuracy
- Target: 95% for typed, 80% for scanned

**Example Evaluation:**
```python
def evaluate_retrieval_quality():
    eval_dataset = load_evaluation_dataset()
    results = []
    
    for query, relevant_docs in eval_dataset:
        search_results = search_engine.search(query, top_k=10)
        recall = calculate_recall(search_results, relevant_docs, k=10)
        ndcg = calculate_ndcg(search_results, relevant_docs, k=10)
        results.append({"query": query, "recall": recall, "ndcg": ndcg})
    
    avg_recall = np.mean([r["recall"] for r in results])
    avg_ndcg = np.mean([r["ndcg"] for r in results])
    
    assert avg_recall >= 0.8, f"Recall@10 below target: {avg_recall}"
    assert avg_ndcg >= 0.75, f"nDCG@10 below target: {avg_ndcg}"
```



## Deployment Architecture

### Deployment Architecture (DigitalOcean)

**Infrastructure:**
```
┌─────────────────────────────────────────────────────────────┐
│        DigitalOcean Managed PostgreSQL ($150 credit)        │
│  - PostgreSQL 15+ with pgvector extension                   │
│  - 1GB RAM, 25GB storage (Basic plan: $15/month)            │
│  - Daily automated backups                                   │
│  - Connection pooling (PgBouncer)                           │
│  - Sufficient for MVP: 72k cases, 1-2M chunks, embeddings   │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│              DigitalOcean Droplet ($150 credit)             │
│  - 2GB RAM, 1 vCPU, 50GB SSD                                │
│  - Ubuntu 22.04 LTS                                          │
│  - Docker + Docker Compose                                   │
│  - Nginx reverse proxy                                       │
│  - SSL/TLS (Let's Encrypt)                                   │
│                                                               │
│  Services:                                                    │
│  ┌─────────────────────────────────────────────────────┐   │
│  │  FastAPI Backend (Uvicorn)                          │   │
│  │  - Port 8000 (internal)                             │   │
│  │  - 2 workers                                         │   │
│  └─────────────────────────────────────────────────────┘   │
│                                                               │
│  ┌─────────────────────────────────────────────────────┐   │
│  │  Next.js Frontend (Static Build)                    │   │
│  │  - Served by Nginx                                   │   │
│  │  - Port 80/443 (external)                           │   │
│  └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│                    Dropbox Storage                           │
│  - 72k PDFs (existing)                                       │
│  - Markdown files (generated)                                │
│  - Accessed via Dropbox API                                  │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│              Thunder Compute (Batch OCR)                     │
│  - A100 GPU instance                                         │
│  - Spin up for batch processing only                         │
│  - $0.66/hour                                                │
│  - Process 1000-5000 docs per session                        │
└─────────────────────────────────────────────────────────────┘
```

### Production Scaling (Post-MVP)

**Infrastructure:**
```
┌─────────────────────────────────────────────────────────────┐
│              DigitalOcean Load Balancer                      │
│  - SSL termination                                           │
│  - Health checks                                             │
│  - Round-robin distribution                                  │
└──────────────────────┬──────────────────────────────────────┘
                       ↓
┌─────────────────────────────────────────────────────────────┐
│           DigitalOcean App Platform (2 instances)           │
│  - Auto-scaling (2-4 instances)                             │
│  - 4GB RAM, 2 vCPU per instance                             │
│  - FastAPI + Next.js                                         │
└─────────────────────────────────────────────────────────────┘
                       ↓
┌─────────────────────────────────────────────────────────────┐
│        DigitalOcean Managed PostgreSQL (4GB RAM)            │
│  - PostgreSQL 15+ with pgvector                             │
│  - 50GB storage                                              │
│  - Daily automated backups                                   │
│  - Point-in-time recovery                                    │
│  - Connection pooling (PgBouncer)                           │
│  - Read replicas for scaling                                │
└─────────────────────────────────────────────────────────────┘
```

### Docker Compose Configuration

**docker-compose.yml:**
```yaml
version: '3.8'

services:
  backend:
    build: ./backend
    ports:
      - "8000:8000"
    environment:
      - DATABASE_URL=${DATABASE_URL}
      - DROPBOX_ACCESS_TOKEN=${DROPBOX_ACCESS_TOKEN}
      - OPENAI_API_KEY=${OPENAI_API_KEY}
      - DEEPSEEK_API_KEY=${DEEPSEEK_API_KEY}
      - ENVIRONMENT=production
    volumes:
      - ./models:/app/models  # Embedding models
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8000/health"]
      interval: 30s
      timeout: 10s
      retries: 3

  frontend:
    build: ./frontend
    ports:
      - "3000:3000"
    environment:
      - NEXT_PUBLIC_API_URL=${API_URL}
    restart: unless-stopped

  nginx:
    image: nginx:alpine
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx.conf:/etc/nginx/nginx.conf
      - ./ssl:/etc/nginx/ssl
    depends_on:
      - backend
      - frontend
    restart: unless-stopped
```

### Environment Variables

**Required Secrets:**
```bash
# Database
DATABASE_URL=postgresql://user:pass@host:5432/appeals_search

# Dropbox
DROPBOX_ACCESS_TOKEN=sl.xxxxxxxxxxxxx

# OpenAI API (for embeddings)
OPENAI_API_KEY=sk-xxxxxxxxxxxxx

# DeepSeek API (for topic classification)
DEEPSEEK_API_KEY=sk-xxxxxxxxxxxxx

# API Security
API_SECRET_KEY=random-secret-key-here
JWT_SECRET=another-random-secret

# Monitoring
SENTRY_DSN=https://xxxxx@sentry.io/xxxxx

# Costs
MONTHLY_BUDGET_LIMIT=100.00
OPENAI_CREDIT_ALERT_THRESHOLD=0.80  # Alert at 80% credit usage
```

### Monitoring and Observability

**Monitoring Stack:**
- **Application Metrics:** Prometheus + Grafana
- **Error Tracking:** Sentry
- **Logging:** Structured JSON logs → DigitalOcean Logs
- **Uptime Monitoring:** UptimeRobot (free tier)

**Key Metrics to Track:**
```python
# Application metrics
query_latency_seconds = Histogram('query_latency_seconds', 'Search query latency')
query_total = Counter('query_total', 'Total queries')
query_errors = Counter('query_errors', 'Query errors', ['error_type'])
zero_results_rate = Gauge('zero_results_rate', 'Percentage of queries with zero results')

# Processing metrics
ocr_quality_score = Histogram('ocr_quality_score', 'OCR quality distribution')
processing_time_seconds = Histogram('processing_time_seconds', 'Document processing time')
processing_errors = Counter('processing_errors', 'Processing errors', ['error_type'])

# API metrics
openai_api_calls = Counter('openai_api_calls', 'OpenAI API calls', ['endpoint'])
openai_api_errors = Counter('openai_api_errors', 'OpenAI API errors', ['error_type'])
openai_tokens_used = Counter('openai_tokens_used', 'OpenAI tokens consumed')
openai_credit_remaining = Gauge('openai_credit_remaining', 'OpenAI credit balance')

# Cost metrics
daily_cost_dollars = Gauge('daily_cost_dollars', 'Daily cost', ['component'])
monthly_cost_dollars = Gauge('monthly_cost_dollars', 'Monthly cost')

# Database metrics
db_connection_pool_size = Gauge('db_connection_pool_size', 'Connection pool size')
db_query_duration_seconds = Histogram('db_query_duration_seconds', 'Database query duration')
```

**Alerting Rules:**
```yaml
alerts:
  - name: HighLatency
    condition: p95_latency > 3s
    action: email_admin
  
  - name: HighErrorRate
    condition: error_rate > 5%
    action: email_admin + slack
  
  - name: DatabaseDown
    condition: db_connection_failures > 5
    action: email_admin + slack + pagerduty
  
  - name: BudgetWarning
    condition: monthly_cost > 80% of budget
    action: email_admin
  
  - name: BudgetExceeded
    condition: monthly_cost > 100% of budget
    action: email_admin + pause_processing
  
  - name: OpenAICreditLow
    condition: openai_credit_remaining < 20% of initial
    action: email_admin
```

### Backup and Recovery

**Backup Strategy:**
- **Database:** Daily automated backups (DigitalOcean Managed PostgreSQL)
- **Point-in-time recovery:** 7-day window
- **Dropbox:** PDFs and Markdown files already backed up by Dropbox
- **Configuration:** Git repository with infrastructure-as-code

**Recovery Procedures:**
1. **Database corruption:** Restore from most recent backup
2. **Application failure:** Redeploy from Docker images
3. **Data loss:** Reprocess documents from Dropbox PDFs
4. **Complete disaster:** Rebuild from scratch using IaC + Dropbox data

**Recovery Time Objective (RTO):** 4 hours
**Recovery Point Objective (RPO):** 24 hours (daily backups)

### Security Considerations

**Authentication & Authorization:**
- API key authentication for programmatic access
- JWT tokens for web UI sessions
- Rate limiting: 60 requests/minute per API key
- CORS configured for specific origins only

**Data Protection:**
- SSL/TLS for all connections (Let's Encrypt)
- Database connections encrypted (SSL mode: require)
- API keys stored in environment variables (never in code)
- Secrets managed via DigitalOcean Secrets or HashiCorp Vault

**Input Validation:**
- Sanitize all user inputs (queries, filters)
- Parameterized SQL queries (prevent injection)
- File upload validation (PDF only, size limits)
- Rate limiting on all endpoints

**Compliance:**
- Assume PINS pre-redaction of personal data
- OGL attribution on all pages
- AI-generated content labeled
- User feedback stored with minimal PII
- GDPR-compliant data handling

### Scaling Considerations

**Vertical Scaling (Post-MVP):**
- Database: DigitalOcean 1GB/25GB → 4GB/50GB → 8GB/100GB (if corpus grows beyond 72k)
- App server: 2GB RAM → 4GB → 8GB (if concurrent users increase)
- Add read replicas for database if read-heavy (unlikely for MVP user base)

**Horizontal Scaling (Future):**
- Multiple app server instances behind load balancer
- Database connection pooling (PgBouncer)
- Redis cache for frequent queries
- CDN for static assets (Cloudflare)

**Performance Optimizations:**
- HNSW index tuning (m, ef_construction, ef_search)
- Query result caching (Redis, 5-minute TTL)
- Embedding model quantization (reduce memory)
- Batch API requests (topic classification)
- Database query optimization (EXPLAIN ANALYZE)

**Cost Optimization:**
- Batch OCR processing (minimize GPU hours)
- Batch embedding API calls (up to 2048 texts per call)
- Use existing OpenAI credits for embeddings
- Leverage free tiers (Supabase, DigitalOcean credit)
- Monitor and alert on budget thresholds
- Consider reducing embedding dimensions (3072 → 1536) if cost becomes issue
- Defer non-critical features (topic classification) if budget tight



## Technology Stack Summary

### Core Technologies

| Layer | Technology | Version | License | Rationale |
|-------|-----------|---------|---------|-----------|
| **OCR** | DeepSeek-OCR | 3B (Oct 2025) | MIT | Native Markdown output, 97% accuracy on legal docs, cost-effective |
| **Fallback OCR** | Tesseract | 5.x | Apache 2.0 | Reliable backup, widely used, free |
| **Embeddings** | OpenAI text-embedding-3-large | Latest | Commercial | State-of-the-art quality, 3072-dim, API-based, leverages existing credits |
| **Reranker** | bge-reranker-base | Latest | MIT | Cross-encoder, proven quality for reranking |
| **LLM** | DeepSeek-V3 | API | Commercial | Cost-effective for topic classification |
| **Vector DB** | pgvector | 0.5+ | PostgreSQL | Native Postgres extension, HNSW support, mature |
| **Database** | PostgreSQL | 15+ | PostgreSQL | Full-text search, JSON support, reliable |
| **Backend** | FastAPI | 0.104+ | MIT | Fast, async, auto-docs, Python 3.11+ |
| **Frontend** | Next.js | 14+ | MIT | React framework, SSR, static export |
| **Language** | Python | 3.11+ | PSF | ML ecosystem, async support |
| **Language** | TypeScript | 5+ | Apache 2.0 | Type safety for frontend |

### Python Dependencies

**Core Libraries:**
```
# OCR and document processing
deepseek-ocr==0.1.0
pytesseract==0.3.10
pdf2image==1.16.3
python-magic==0.4.27

# Embeddings and ML
openai==1.3.0  # For embeddings API
numpy==1.24.3
scikit-learn==1.3.0
sentence-transformers==2.2.2  # For reranker only

# Database
psycopg2-binary==2.9.9
pgvector==0.2.3
sqlalchemy==2.0.23
alembic==1.12.1

# API and web
fastapi==0.104.1
uvicorn==0.24.0
pydantic==2.5.0
python-multipart==0.0.6

# External APIs
dropbox==11.36.2
httpx==0.25.0  # For DeepSeek API calls

# Utilities
python-dotenv==1.0.0
tiktoken==0.5.1
markdown==3.5.1
pyyaml==6.0.1

# Monitoring and logging
prometheus-client==0.19.0
sentry-sdk==1.38.0
structlog==23.2.0

# Testing
pytest==7.4.3
pytest-asyncio==0.21.1
pytest-cov==4.1.0
locust==2.18.0
```

### Infrastructure Dependencies

**Development:**
- Docker 24+
- Docker Compose 2.20+
- Git 2.40+
- Make (for task automation)

**Production:**
- DigitalOcean Droplet (Ubuntu 22.04 LTS)
- Nginx 1.24+
- Let's Encrypt (Certbot)
- Supabase (MVP) or DigitalOcean Managed PostgreSQL (Production)

**GPU Processing:**
- Thunder Compute A100 instance
- CUDA 12.0+
- cuDNN 8.9+

## Design Decisions and Rationales

### Why DeepSeek-OCR over Tesseract?

**Decision:** Use DeepSeek-OCR as primary, Tesseract as fallback

**Rationale:**
- Native Markdown output (preserves structure without post-processing)
- 97% accuracy on legal documents (vs ~85% for Tesseract)
- Handles tables and complex layouts better
- MIT license (permissive)
- Cost-effective: $0.66/hour A100 GPU, ~1000 pages/hour = $0.0007/page

**Trade-offs:**
- Newer model (less battle-tested than Tesseract)
- Requires GPU (but batch processing minimizes cost)
- Fallback to Tesseract mitigates risk

### Why OpenAI Embeddings?

**Decision:** Use OpenAI text-embedding-3-large for embeddings

**Rationale:**
- State-of-the-art quality (best-in-class for semantic search)
- 3072 dimensions (can be reduced to 1536 or 768 for cost/performance trade-off)
- Leverages existing OpenAI credits
- No local model management or infrastructure required
- API-based: simple integration, automatic updates
- Proven performance on legal and formal text
- Batch API support (up to 2048 texts per call)

**Trade-offs:**
- API costs (but mitigated by existing credits)
- Requires internet connectivity (not fully offline)
- Vendor dependency (but can migrate to open-source later if needed)
- Larger vector dimensions = more storage (but pgvector handles it well)

### Why Hybrid Search (Vector + Lexical)?

**Decision:** Combine pgvector similarity search with Postgres full-text search using RRF

**Rationale:**
- Vector search: captures semantic meaning, handles paraphrasing
- Lexical search: precise matching for case numbers, policy references, technical terms
- RRF fusion: proven method for combining rankings
- Planning professionals need both: "find appeals about heritage" (semantic) + "APP/X1234/Y/12/3456789" (exact)

**Trade-offs:**
- More complex than pure vector search
- Slightly higher latency (but parallelizable)
- Requires tuning RRF parameters

### Why PostgreSQL + pgvector over Dedicated Vector DB?

**Decision:** Use PostgreSQL with pgvector extension (DigitalOcean Managed)

**Rationale:**
- Single database for metadata + vectors (simpler architecture)
- Mature, reliable, well-understood
- HNSW index support (fast approximate search)
- Full-text search built-in (tsvector)
- DigitalOcean Managed PostgreSQL includes automated backups, connection pooling
- Covered by $150 DigitalOcean credit

**Trade-offs:**
- Not as fast as specialized vector DBs (Pinecone, Weaviate) at massive scale
- HNSW index build time can be slow for large datasets
- But: sufficient for 1-2M vectors, and we can migrate later if needed

### Why Batch Processing over Real-Time OCR?

**Decision:** Process corpus in batches, not on-demand

**Rationale:**
- Cost optimization: spin up GPU only when needed ($48-95 total for 72k docs)
- Quality validation: check first 1000 docs before committing to remaining corpus
- Incremental progress: process 1000-5000 docs per session (~15-20 sessions total)
- Error handling: retry and fallback strategies
- 72k documents is finite corpus (not continuous stream)
- Full corpus processing is MVP deliverable (not a subset)

**Trade-offs:**
- Cannot process new documents immediately
- Requires orchestration logic
- But: aligns with use case (historical corpus, not real-time ingestion)

### Why FastAPI over Flask/Django?

**Decision:** Use FastAPI for backend

**Rationale:**
- Async support (important for parallel vector + lexical search)
- Auto-generated OpenAPI docs (Swagger UI)
- Type hints and validation (Pydantic)
- Fast development iteration
- Modern Python 3.11+ features

**Trade-offs:**
- Smaller ecosystem than Flask/Django
- Less mature (but stable enough for production)
- But: best fit for ML/AI APIs

### Why DigitalOcean Managed PostgreSQL from Start?

**Decision:** Use DigitalOcean Managed PostgreSQL from the beginning (no Supabase MVP)

**Rationale:**
- Supabase free tier too small (500MB) for full 72k corpus with 1-2M chunks
- DigitalOcean 1GB plan with 25GB storage ($15/month) covered by $150 credit (10 months runway)
- Sufficient for MVP: 72k cases + 1-2M chunks + embeddings (~15-20GB estimated)
- Avoids migration complexity and data transfer
- Production-ready from day one (automated backups, connection pooling)
- pgvector extension available on DigitalOcean Managed PostgreSQL
- Single infrastructure provider simplifies management

**Trade-offs:**
- No free tier (but credit covers costs)
- Slightly more setup than Supabase
- But: cleaner path, no migration needed, production-ready infrastructure

### Why Markdown-Aware Chunking?

**Decision:** Respect Markdown structure when chunking (headers, paragraphs)

**Rationale:**
- Planning decisions have clear structure (site description, policy analysis, reasoning, conclusion)
- Semantic boundaries align with document structure
- Preserves context (section headings)
- Better retrieval quality (chunks are coherent units)
- Citation anchors more meaningful

**Trade-offs:**
- More complex than fixed-size chunking
- Requires Markdown parsing
- But: significantly improves retrieval quality for structured documents

### Why RRF over Learned Fusion?

**Decision:** Use Reciprocal Rank Fusion (RRF) to combine vector and lexical results

**Rationale:**
- Simple, parameter-free (only k=60 to tune)
- Proven effective in hybrid search systems
- No training data required
- Interpretable (can debug ranking)
- Fast to compute

**Trade-offs:**
- Learned fusion (e.g., LambdaMART) might perform better
- But: requires training data and adds complexity
- RRF is good enough for MVP, can upgrade later

### Why Cross-Encoder Reranking?

**Decision:** Use bge-reranker-base to refine top-100 to top-10

**Rationale:**
- Cross-encoders more accurate than bi-encoders for ranking
- Processes query + document together (captures interaction)
- Significant quality improvement for top results
- Aligns with BGE embedding ecosystem
- Acceptable latency for top-100 candidates

**Trade-offs:**
- Slower than bi-encoder scoring (but only for top-100)
- Requires additional model in memory
- But: quality improvement justifies cost

## Incremental Updates Strategy (Post-MVP)

### Daily Processing Workflow

After the initial corpus is processed, the system needs to stay current with newly published appeal decisions. PINS publishes approximately 10-40 new decisions per weekday.

**Daily Processing Schedule:**
```
Every weekday at 6:00 AM (automated via cron/GitHub Actions):

1. Document Discovery (5 minutes)
   - Check PINS portal for new decisions published in last 24 hours
   - Download new PDFs to Dropbox
   - Typical volume: 10-40 documents/day

2. OCR Processing (15-30 minutes)
   - Spin up Thunder Compute A100 GPU instance
   - Process all new PDFs through DeepSeek-OCR → Markdown
   - Store Markdown in Dropbox
   - Shut down GPU instance
   - Cost: $0.15-0.30/day

3. Indexing (10-20 minutes, runs on Droplet CPU)
   - Chunk Markdown documents
   - Generate embeddings (BGE-base-en-v1.5)
   - Extract metadata
   - Classify topics (DeepSeek-V3 API)
   - Insert into PostgreSQL database

4. Validation & Reporting (5 minutes)
   - Verify all documents processed successfully
   - Check OCR quality scores
   - Generate daily processing report
   - Alert if errors exceed threshold

Total time: 35-60 minutes/day
Total cost: $0.15-0.30/day = $3-6/month
```

### Implementation Architecture

**Automated Processing Pipeline:**
```python
# daily_update.py - Runs via cron or GitHub Actions

class DailyUpdatePipeline:
    def run(self):
        # 1. Discover new documents
        new_pdfs = self.discover_new_appeals()
        if not new_pdfs:
            logger.info("No new appeals found")
            return
        
        # 2. Download PDFs
        self.download_pdfs(new_pdfs)
        
        # 3. Spin up GPU and process OCR
        gpu_instance = self.start_gpu_instance()
        markdown_files = self.process_ocr(new_pdfs, gpu_instance)
        self.stop_gpu_instance(gpu_instance)
        
        # 4. Process on Droplet (chunking, embeddings, topics)
        for markdown_file in markdown_files:
            chunks = self.chunk_document(markdown_file)
            embeddings = self.generate_embeddings(chunks)
            topics = self.classify_topics(markdown_file)
            metadata = self.extract_metadata(markdown_file)
            
            # 5. Update database
            self.insert_to_database(chunks, embeddings, topics, metadata)
        
        # 6. Generate report
        self.generate_report(new_pdfs, markdown_files)
```

**Deployment Options:**

**Option A: Cron Job on Local Machine**
```bash
# crontab -e
0 6 * * 1-5 /path/to/venv/bin/python /path/to/daily_update.py
```

**Option B: GitHub Actions (Recommended)**
```yaml
# .github/workflows/daily-update.yml
name: Daily Appeal Processing
on:
  schedule:
    - cron: '0 6 * * 1-5'  # 6 AM weekdays
  workflow_dispatch:  # Manual trigger

jobs:
  process-appeals:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - name: Setup Python
        uses: actions/setup-python@v4
        with:
          python-version: '3.11'
      - name: Install dependencies
        run: pip install -r requirements.txt
      - name: Run daily processing
        env:
          DROPBOX_TOKEN: ${{ secrets.DROPBOX_TOKEN }}
          DATABASE_URL: ${{ secrets.DATABASE_URL }}
          THUNDER_API_KEY: ${{ secrets.THUNDER_API_KEY }}
          DEEPSEEK_API_KEY: ${{ secrets.DEEPSEEK_API_KEY }}
        run: python scripts/daily_update.py
```

**Option C: DigitalOcean Droplet Cron**
```bash
# Run directly on the Droplet
0 6 * * 1-5 cd /app && /usr/bin/python3 scripts/daily_update.py
```

### Zero-Downtime Updates

**Strategy:** New documents are added to the database without disrupting search service.

**Implementation:**
1. All database inserts use transactions
2. HNSW index updates are incremental (no rebuild needed)
3. Search queries continue during updates
4. New documents appear in search results immediately after commit

**Database Transaction:**
```python
with db.transaction():
    # Insert appeal case
    case_id = db.insert_appeal_case(metadata)
    
    # Insert chunks with embeddings
    for chunk, embedding in zip(chunks, embeddings):
        db.insert_chunk(case_id, chunk, embedding)
    
    # Insert topics
    for topic in topics:
        db.insert_topic(case_id, topic)
    
    # Commit makes new data searchable immediately
```

### Error Handling for Daily Updates

**Failure Scenarios:**

1. **PINS Portal Unavailable**
   - Retry 3 times with exponential backoff
   - If still failing, alert administrator
   - Skip day, will catch up next day

2. **GPU Instance Fails to Start**
   - Retry with different GPU provider (Lambda Labs backup)
   - If both fail, queue documents for next day
   - Alert administrator

3. **OCR Quality Below Threshold**
   - Flag documents for manual review
   - Still index with warning label
   - Generate quality report

4. **Database Connection Failure**
   - Retry with exponential backoff
   - Store processed data locally as backup
   - Retry insertion when database recovers

**Monitoring:**
- Daily processing report emailed to administrator
- Slack/Discord notification on failures
- Dashboard showing processing history and success rates

### Cost Analysis (Post-MVP)

**Monthly Costs with Daily Processing:**

| Component | Cost | Notes |
|-----------|------|-------|
| DigitalOcean Managed PostgreSQL (1GB) | $15/month | Database hosting |
| DigitalOcean Droplet (2GB RAM) | $12/month | Application hosting |
| Thunder Compute GPU (daily) | $3-6/month | 15-30 min/day × 20 weekdays |
| DeepSeek-V3 API (topic classification) | $2-3/month | ~40 docs/day × 20 weekdays |
| Dropbox Storage | $0 | Existing account |
| **Total** | **$32-36/month** | Fully operational system |

**Annual Cost:** ~$384-432/year

**Note:** DigitalOcean $150 credit covers first 4-5 months of operation

**Cost Optimization:**
- Process only on weekdays (skip weekends when PINS doesn't publish)
- Batch topic classification (reduce API calls)
- Use smaller GPU instance if available (<$0.66/hour)
- Monitor and adjust based on actual volume

### Scaling Considerations

**If Daily Volume Increases (>100 docs/day):**

1. **Increase GPU Time:**
   - Still cost-effective: 1 hour GPU = $0.66 = ~1000 pages
   - 100 docs × 10 pages = 1000 pages = $0.66/day

2. **Optimize Processing:**
   - Parallel OCR processing (multiple GPUs)
   - Batch embedding generation (process 100 chunks at once)
   - Async database inserts

3. **Consider Continuous Processing:**
   - Keep GPU instance running during business hours
   - Process documents as they're published
   - Cost: ~$5/day (8 hours) = $100/month
   - Only viable if real-time updates are critical

### Backup and Recovery

**Daily Backups:**
- DigitalOcean Managed PostgreSQL: Automated daily backups (included)
- Dropbox: PDFs and Markdown files automatically versioned
- Processing logs: Stored in Dropbox for 90 days

**Recovery Scenarios:**
1. **Missed Daily Run:** Next run will catch up (processes last 48 hours)
2. **Corrupted Data:** Restore from previous day's backup, reprocess
3. **Complete Failure:** Reprocess from Dropbox PDFs (all source data preserved)

## Open Questions and Future Considerations

### Query Expansion

**Question:** Should we implement query expansion using LLM?

**Current Decision:** Defer to post-MVP

**Rationale:**
- Adds complexity and API costs
- Hybrid search already handles some query variations
- User feedback will inform if needed
- Can add later if zero-results rate is high

### Caching Strategy

**Question:** Should we cache query results?

**Current Decision:** Not for MVP, consider for production

**Rationale:**
- MVP has low query volume (3-5 test users)
- Cache invalidation complexity
- But: production should cache frequent queries (Redis, 5-min TTL)

### Multi-Tenancy

**Question:** Should we support multiple organizations with data isolation?

**Current Decision:** Single-tenant for MVP

**Rationale:**
- PINS data is public (no isolation needed)
- Simplifies architecture
- But: if building commercial product, add tenant_id to all tables

### Answer Generation (RAG)

**Question:** Should we generate direct answers to queries?

**Current Decision:** Defer to Phase 2 (post-MVP)

**Rationale:**
- Retrieval-only is safer (no hallucination risk)
- Users can read source documents
- Adds LLM API costs
- But: high-value feature for future (cite sources, summarize reasoning)

### Knowledge Graph

**Question:** Should we build a knowledge graph linking appeals, policies, and locations?

**Current Decision:** Defer to Phase 3

**Rationale:**
- Significant engineering effort
- Requires entity extraction and linking
- Hybrid search sufficient for MVP
- But: valuable for advanced analytics (policy impact analysis, precedent chains)

### Real-Time Processing

**Question:** Should we support real-time ingestion of new appeals?

**Current Decision:** Daily batch processing (implemented post-MVP)

**Rationale:**
- Historical corpus is finite (72k documents)
- New appeals published daily (10-40 documents/weekday)
- Daily batch processing is cost-effective ($3-6/month)
- Provides next-day availability (sufficient for planning professionals)
- Real-time processing would require keeping GPU running 24/7 ($500+/month)
- But: if real-time becomes critical, can implement continuous processing

## Conclusion

This design provides a comprehensive blueprint for building the Appeals Semantic Search System. Key strengths:

**Pragmatic Technology Choices:**
- Open-source models (DeepSeek-OCR, BGE embeddings)
- Proven architecture (hybrid retrieval, reranking)
- Cost-effective infrastructure (DigitalOcean Managed PostgreSQL + Droplet, covered by $150 credit)

**Quality-Driven:**
- OCR validation with quality thresholds
- Evaluation metrics (Recall@10, nDCG@10)
- User feedback loop
- Comprehensive testing strategy

**Production-Ready:**
- Error handling and resilience (retry, fallback, circuit breaker)
- Monitoring and observability (Prometheus, Sentry)
- Security considerations (auth, rate limiting, encryption)
- Backup and recovery procedures

**Scalable:**
- Incremental processing with validation gates
- Horizontal scaling path (load balancer, multiple instances)
- Database optimization (HNSW index, connection pooling)
- Cost monitoring and budget alerts

**Sustainable Operations:**
- Daily processing strategy for new appeals ($3-6/month for OCR)
- Automated pipeline via GitHub Actions or cron
- Zero-downtime updates (incremental database inserts)
- Total operational cost: $32-36/month post-MVP

The design balances MVP speed (8-week timeline) with production quality, using production-grade infrastructure from the start (DigitalOcean Managed PostgreSQL) to avoid migration complexity. The MVP scope includes processing the full 72,000 document corpus with incremental validation gates to ensure quality. Post-MVP, the system maintains currency through automated daily processing of new appeals (10-40 documents/weekday) at minimal cost. The design provides clear upgrade paths for future enhancements (RAG answers, query expansion, knowledge graphs).
