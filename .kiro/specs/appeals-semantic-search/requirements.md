# Requirements Document

## Introduction

The Appeals Semantic Search System enables planning professionals to search and analyze UK Planning Inspectorate (PINS) appeal decisions using semantic search capabilities. The system processes 72,000+ planning appeal decision letters (PDFs) through OCR, converts them to structured data, generates embeddings, and provides hybrid retrieval combining vector similarity with traditional filters. Users can query by meaning and context rather than exact keywords, with results linking back to source documents and maintaining full citation trails.

## Glossary

- **System**: The Appeals Semantic Search System
- **User**: Planning professionals (consultants, local authority officers, inspectors)
- **Appeal Decision**: A PDF document containing a planning inspector's decision letter
- **PINS**: Planning Inspectorate, the UK government body that handles planning appeals
- **OCR Pipeline**: The batch processing system that converts PDFs to Markdown using DeepSeek-OCR
- **Embedding Service**: The component that generates vector embeddings using BGE-base-en-v1.5
- **Search Engine**: The hybrid retrieval system combining pgvector and Postgres full-text search
- **Chunk**: A semantically meaningful segment of text from an appeal decision (200-500 tokens)
- **LPA**: Local Planning Authority
- **Metadata Store**: PostgreSQL database containing structured appeal information (case numbers, dates, LPAs, etc.)
- **Vector Store**: pgvector extension in DigitalOcean Managed PostgreSQL storing embeddings with HNSW index
- **Reranker**: Cross-encoder model (bge-reranker-base) that refines top 50 RRF-fused candidates to top 15 results by computing (query, chunk) relevance scores
- **Query Expansion**: Process of generating exactly 6 query variants (3 semantic paraphrases + 3 keyword-focused with domain synonyms) using LLM and curated synonym maps
- **RRF**: Reciprocal Rank Fusion with alpha=0.6 (default), combining vector and lexical ranked lists using formula: score = 0.6/(vec_rank+60) + 0.4/(lex_rank+60)
- **HNSW**: Hierarchical Navigable Small World, an approximate nearest neighbor index algorithm with build-time parameters (m=16, ef_construction=200) and query-time parameter ef_search (40-120)
- **ef_search**: HNSW query-time parameter controlling search accuracy vs speed tradeoff (range: 40-120)
- **Section Type**: Classification of document sections (inspector reasoning, policy analysis, site description, conditions, procedural)
- **Quality Threshold**: Minimum OCR quality score computed by validate_ocr_quality() function:
  - Typed documents: ≥95% of documents must achieve quality score ≥0.85
  - Scanned documents: ≥80% of documents must achieve quality score ≥0.75
  - Tables: Must be preserved correctly in Markdown format (|, ---, column alignment)
  - Quality score factors: char_ratio (0.5-2.0), has_tables, paragraph_count (≥3), no OCR artifacts
- **Citation Anchor**: Reference format linking search results to source (case_number:page:paragraph)
- **Topic Classifier**: LLM-based component that assigns controlled vocabulary topics to appeal decisions
- **Evaluation Dataset**: Curated set of queries with expert-annotated relevant results for measuring retrieval quality
- **Recall@K**: Proportion of relevant results found in top K results
- **nDCG@K**: Normalized Discounted Cumulative Gain at position K, measuring ranking quality
- **Fallback OCR**: (Post-MVP Scope) Backup OCR system (Tesseract or AWS Textract) to be implemented only if DeepSeek-OCR quality validation fails in Week 1-2. Not included in MVP to reduce complexity

## Requirements

### Requirement 1: Document Processing Pipeline

**User Story:** As a system administrator, I want to process planning appeal PDFs through OCR so that the text content becomes searchable and analyzable.

#### Acceptance Criteria

1. WHEN the OCR Pipeline receives a PDF file, THE System SHALL extract text content and convert it to Markdown format using DeepSeek-OCR 3B model
2. WHEN the OCR Pipeline processes a document, THE System SHALL preserve document structure including headings, paragraphs, tables, and lists in the Markdown output
3. WHEN the OCR Pipeline completes processing, THE System SHALL generate a quality score indicating OCR confidence for each document
4. IF a document quality score falls below 0.70 (critical threshold), THEN THE System SHALL flag the document for manual review and SHALL increment the low_quality_count metric
5. WHEN the OCR Pipeline processes documents, THE System SHALL store both the original PDF and the generated Markdown in Dropbox with consistent naming conventions

### Requirement 2: Text Chunking and Embedding Generation

**User Story:** As a system administrator, I want appeal decisions split into semantic chunks with embeddings so that search can retrieve relevant passages rather than entire documents.

#### Acceptance Criteria

1. WHEN the System receives Markdown content, THE System SHALL split the content into Chunks respecting document structure boundaries (sections, paragraphs)
2. WHEN the System creates Chunks, THE System SHALL ensure each Chunk contains between 200 and 500 tokens with 50-token overlap between consecutive Chunks
3. WHEN the System creates a Chunk, THE Embedding Service SHALL generate a 768-dimensional vector embedding using BGE-base-en-v1.5 model
4. WHEN the System stores a Chunk, THE System SHALL record a Citation Anchor linking the Chunk to its source document location (case number, page number, paragraph number)
5. WHEN the System processes a document, THE System SHALL store all Chunks and embeddings in the Vector Store with references to the Metadata Store

### Requirement 3: Metadata Extraction and Storage

**User Story:** As a system administrator, I want structured metadata extracted from appeal decisions so that users can filter and refine search results.

#### Acceptance Criteria

1. WHEN the System processes an appeal decision, THE System SHALL extract case number, decision date, LPA, appeal type, and decision outcome from the document
2. WHEN the System extracts metadata, THE System SHALL validate that case numbers follow PINS reference format (e.g., APP/X1234/Y/12/3456789)
3. WHEN the System stores metadata, THE Metadata Store SHALL record all 46 metadata fields from the existing casework dataset
4. WHEN the System encounters missing or invalid metadata, THE System SHALL log the issue and continue processing with available data
5. WHEN the System completes metadata extraction, THE System SHALL create database records linking metadata to document storage locations and Chunks

### Requirement 4: Multi-Query Expansion

**User Story:** As a planning professional, I want my search queries automatically expanded with semantic paraphrases and keyword variants so that I can find relevant cases even when I don't use exact terminology.

#### Acceptance Criteria

1. WHEN a User submits a search query, THE System SHALL generate exactly 6 query reformulations: 3 semantic paraphrases AND 3 keyword-focused variants with planning domain synonyms
2. WHEN the System generates query expansions, THE System SHALL include planning term synonyms (heritage asset/listed building, amenity/living conditions, overlooking/overbearing) and policy references (NPPF paragraphs, local plan codes)
3. WHEN the System has generated query expansions, THE System SHALL limit each expansion to 8 tokens or fewer to maintain precision
4. WHEN the System generates expansions, THE System SHALL cache expansion results per query hash to reduce latency for similar queries
5. WHEN the System completes query expansion, THE System SHALL retrieve candidate results for each expanded query variant in parallel
6. WHEN the System generates semantic paraphrases, THE System SHALL use an LLM (DeepSeek-V3) with the following prompt template: "You are helping search UK planning appeal decisions. Given the user question, produce 3 semantic paraphrases that capture the same meaning but use different wording. Include planning terminology where appropriate. No quotes. One per line."
7. WHEN the System generates keyword-focused variants, THE System SHALL apply domain-specific synonym expansion using the curated synonym map: heritage asset ↔ listed building ↔ conservation area ↔ historic building; amenity ↔ living conditions ↔ residential amenity; overlooking ↔ overbearing ↔ loss of privacy ↔ visual intrusion; character and appearance ↔ visual impact ↔ street scene; materials ↔ finishes ↔ external materials ↔ unsympathetic materials; highways ↔ highway safety ↔ traffic ↔ access ↔ parking; green belt ↔ openness ↔ inappropriate development; grey belt ↔ previously developed land ↔ brownfield
8. WHEN the System caches expansion results, THE System SHALL compute a query hash (SHA-256 of normalized lowercase query text) and SHALL store expansions in a cache table (query_hash, expansions_json, created_at) with 7-day TTL to reduce API costs and latency
9. WHEN the System retrieves candidates for expanded queries, THE System SHALL execute vector search and full-text search in parallel for all 6 expansions simultaneously, then SHALL union results before applying RRF fusion

### Requirement 5: Hybrid Search Implementation

**User Story:** As a planning professional, I want to search appeal decisions using natural language queries so that I can find relevant cases based on meaning and context.

#### Acceptance Criteria

1. WHEN the Search Engine processes expanded queries, THE System SHALL generate query embeddings for each variant using the same BGE-base-en-v1.5 model used for document embeddings
2. WHEN the Search Engine performs vector search, THE System SHALL use HNSW indexing with cosine distance and tunable ef_search parameter (40-120) to retrieve candidates
3. WHEN the Search Engine performs full-text search, THE System SHALL query precomputed weighted tsvector columns with A-weight for headings, B-weight for section titles, and C-weight for body text
4. WHEN the Search Engine retrieves results from all expanded queries, THE System SHALL union the results and apply Reciprocal Rank Fusion (RRF) with alpha parameter 0.6 to produce unified rankings
5. WHEN the Search Engine produces unified rankings from RRF fusion, THE System SHALL pass the top 50 candidates to the Reranker, which SHALL apply bge-reranker-base cross-encoder scoring and SHALL return the top 15 most relevant Chunks ordered by cross-encoder relevance score
6. WHEN the System creates HNSW indexes on the embeddings table, THE System SHALL use the following parameters: Index type HNSW with vector_cosine_ops, m = 16 (number of bi-directional links per node), ef_construction = 200 (size of dynamic candidate list during index build), SQL: CREATE INDEX idx_embeddings_hnsw ON embeddings USING hnsw (embedding vector_cosine_ops) WITH (m = 16, ef_construction = 200)
7. WHEN the System performs vector search queries at runtime, THE System SHALL support tunable ef_search parameter (range: 40-120) to balance accuracy vs speed based on filter selectivity: ef_search = 40 for highly selective filters (LPA + date + decision type), ef_search = 80 for moderate filters (LPA or date range), ef_search = 120 for broad searches (no filters or single filter). Higher ef_search values improve recall at the cost of latency
8. WHEN the Reranker scores candidates, THE System SHALL compute cross-encoder scores by passing (query, chunk_text) pairs through bge-reranker-base model, SHALL normalize scores to [0,1] range, and SHALL sort by score descending to select top 15 results
9. WHEN the System applies Reciprocal Rank Fusion, THE System SHALL use default alpha=0.6 (60% weight to semantic/vector results, 40% weight to lexical/keyword results) unless overridden by Week 5 evaluation tuning results. The RRF formula SHALL be: score(chunk) = alpha × (1 / (vector_rank + 60)) + (1 - alpha) × (1 / (lexical_rank + 60)) where vector_rank and lexical_rank are 0-indexed positions in their respective result lists, and constant 60 prevents division by zero and reduces rank position sensitivity

### Requirement 6: Two-Tier Retrieval Architecture

**User Story:** As a planning professional, I want to search at both case level (for discovery) and section level (for specific passages) so that I can efficiently find relevant appeals and then drill into detailed reasoning.

#### Acceptance Criteria

1. WHEN a User performs a search, THE System SHALL provide a case-level retrieval path that searches metadata, parties, LPA, and policy mentions to identify relevant appeal cases
2. WHEN a User performs a search, THE System SHALL provide a section-level retrieval path that searches Chunks to extract specific passages and reasoning
3. WHEN the System displays search results, THE System SHALL show top cases in a discovery view with metadata summaries
4. WHEN a User selects a case from the discovery view, THE System SHALL display the best matching passages from that case with Citation Anchors
5. WHEN the System performs case-level retrieval, THE System SHALL index and search case references, policy codes (NPPF paragraphs, local plan policies), and topic classifications

### Requirement 7: Chunk Adjacency Context

**User Story:** As a planning professional, I want search results to include surrounding context from adjacent chunks so that I can understand reasoning that spans multiple paragraphs.

#### Acceptance Criteria

1. WHEN the System scores a matching Chunk, THE System SHALL retrieve the immediately preceding and following Chunks (i-1, i, i+1) to form a context window
2. WHEN the System forms a context window, THE System SHALL apply weights of 0.2 to adjacent Chunks and 1.0 to the primary matching Chunk
3. WHEN the System calculates final relevance scores, THE System SHALL incorporate adjacency-weighted scores to boost matches with strong surrounding context
4. WHEN the System prevents duplicate windows, THE System SHALL use stable window identifiers to ensure each Chunk appears in only one window per result set
5. WHEN the System displays results with adjacency context, THE System SHALL visually distinguish the primary matching Chunk from adjacent context Chunks

### Requirement 8: Full-Text Search Optimization

**User Story:** As a system administrator, I want full-text search configured with weighted fields, phrase support, and domain synonyms so that lexical retrieval performs optimally for planning terminology.

#### Acceptance Criteria

1. WHEN the System indexes Chunks for full-text search, THE System SHALL precompute weighted tsvector columns rather than computing to_tsvector at query time
2. WHEN the System creates tsvector columns, THE System SHALL apply A-weight to headings, B-weight to section titles, and C-weight to body text
3. WHEN the System processes full-text queries, THE System SHALL support phrase queries using phraseto_tsquery for multi-word planning terms (e.g., "character and appearance")
4. WHEN the System processes full-text queries, THE System SHALL expand queries with domain-specific synonyms at query time using a curated synonym map
5. WHEN the System creates full-text indexes, THE System SHALL use GIN indexes on precomputed tsvector columns to ensure sub-second query performance

### Requirement 9: Section-Type Weighting

**User Story:** As a planning professional, I want matches in inspector reasoning sections weighted higher than site descriptions so that search prioritizes substantive decision-making content.

#### Acceptance Criteria

1. WHEN the System creates Chunks, THE System SHALL classify each Chunk by section type (inspector reasoning, policy analysis, site description, conditions, procedural matters)
2. WHEN the System scores search results, THE System SHALL apply section-type weights with inspector reasoning weighted 1.0, policy analysis 0.9, site description 0.6, and conditions 0.5
3. WHEN the System stores Chunks, THE Metadata Store SHALL record section type classification for each Chunk
4. WHEN the System displays results, THE System SHALL show section type labels to help Users understand the context of each result
5. WHEN the System calculates final rankings, THE System SHALL combine section-type weights with relevance scores before reranking

### Requirement 10: Metadata Filtering

**User Story:** As a planning professional, I want to filter search results by LPA, date range, appeal type, inspector, procedure, and decision outcome so that I can narrow results to relevant cases.

#### Acceptance Criteria

1. WHEN a User applies an LPA filter, THE Search Engine SHALL restrict results to appeal decisions from the specified Local Planning Authority
2. WHEN a User applies a date range filter, THE Search Engine SHALL restrict results to decisions made within the specified start and end dates
3. WHEN a User applies an appeal type filter, THE Search Engine SHALL restrict results to the specified appeal types (e.g., householder, enforcement, commercial)
4. WHEN a User applies a decision outcome filter, THE Search Engine SHALL restrict results to decisions with the specified outcome (allowed, dismissed, split decision)
5. WHEN a User applies multiple filters simultaneously, THE Search Engine SHALL apply all filters using AND logic before performing semantic search

### Requirement 11: Search Results Presentation

**User Story:** As a planning professional, I want search results to show relevant text excerpts with context and source citations so that I can quickly assess relevance and access full documents.

#### Acceptance Criteria

1. WHEN the System returns search results, THE System SHALL display each result with the Chunk text, relevance score, and Citation Anchor
2. WHEN the System displays a result, THE System SHALL include metadata context (case number, LPA, decision date, appeal type, outcome)
3. WHEN the System displays a result, THE System SHALL provide a clickable link to view the full appeal decision PDF
4. WHEN a User clicks a Citation Anchor, THE System SHALL open the source PDF at the specific page and paragraph location
5. WHEN the System displays results, THE System SHALL show results in descending order of relevance score with pagination supporting 10 results per page

### Requirement 12: OCR Quality Validation

**User Story:** As a system administrator, I want to validate OCR quality on sample documents before processing the full corpus so that I can ensure acceptable accuracy levels.

#### Acceptance Criteria

1. WHEN the System begins OCR validation, THE System SHALL process a sample of 20-30 diverse appeal decisions representing typed documents, scanned documents, and documents with tables
2. WHEN the System completes OCR on validation samples, THE System SHALL calculate accuracy metrics by comparing OCR output against manually verified ground truth
3. IF fewer than 95% of typed documents achieve quality score ≥0.85 in the validation sample, THEN THE System SHALL halt full corpus processing and SHALL alert the administrator with detailed failure report
4. IF fewer than 80% of scanned documents achieve quality score ≥0.75 in the validation sample, THEN THE System SHALL halt full corpus processing and SHALL alert the administrator with detailed failure report
5. WHEN validation passes Quality Thresholds, THE System SHALL log validation results and proceed with full corpus processing
6. WHEN the System validates table preservation quality, THE System SHALL verify that tables contain Markdown table syntax (|, ---) and SHALL require ≥80% of documents with tables to preserve table structure correctly, otherwise SHALL halt processing

### Requirement 13: Batch Processing Management

**User Story:** As a system administrator, I want to process the 72,000 appeal decisions in manageable batches so that I can monitor progress, validate quality, and adjust the pipeline as needed.

#### Acceptance Criteria

1. WHEN the System begins batch processing, THE System SHALL divide the corpus into batches of 1,000-5,000 documents grouped by year or LPA
2. WHEN the System processes a batch, THE System SHALL track processing status (pending, in-progress, completed, failed) for each document
3. WHEN the System completes a batch, THE System SHALL generate a batch report showing processing time, success rate, quality scores, and error counts
4. IF a batch fails Quality Thresholds or exceeds error rate limits (>5% failures), THEN THE System SHALL pause processing and alert the administrator
5. WHEN the System encounters processing errors, THE System SHALL log detailed error information and continue processing remaining documents in the batch

### Requirement 14: Performance and Scalability

**User Story:** As a planning professional, I want search queries to return results within 2 seconds so that I can efficiently research multiple cases.

#### Acceptance Criteria

1. WHEN a User submits a search query, THE Search Engine SHALL return results with p95 latency below 2 seconds under load of 100 concurrent users
2. WHEN the Vector Store contains 1-2 million Chunks, THE System SHALL use HNSW indexing to maintain sub-second vector similarity search performance
3. WHEN the System performs hybrid search, THE System SHALL execute vector search and full-text search in parallel to minimize total query time
4. WHEN the System experiences high query volume, THE System SHALL implement rate limiting at 60 requests per minute per user to prevent resource exhaustion
5. WHEN the Database reaches 80% capacity, THE System SHALL alert the administrator to scale storage resources

### Requirement 15: Data Quality and Compliance

**User Story:** As a system administrator, I want the system to maintain data quality and comply with UK GDPR and Open Government Licence requirements so that the service operates legally and ethically.

#### Acceptance Criteria

1. WHEN the System processes appeal decisions, THE System SHALL assume PINS has pre-redacted personal information and SHALL NOT perform additional redaction
2. WHEN the System displays appeal content, THE System SHALL include Open Government Licence attribution on all pages showing decision text
3. WHEN the System generates topic classifications using DeepSeek-V3, THE System SHALL label these fields as "AI-generated" in the user interface
4. WHEN a User views search results, THE System SHALL provide a "Report Issue" button allowing users to flag inaccurate or problematic content
5. WHEN the System stores data, THE System SHALL implement versioning for all processed documents to support reprocessing and quality improvements

### Requirement 16: Retrieval Telemetry and Evaluation

**User Story:** As a system administrator, I want detailed telemetry on retrieval performance so that I can measure improvements from multi-query expansion, reranking, and other optimizations.

#### Acceptance Criteria

1. WHEN the System processes a search query, THE System SHALL log per-stage candidates, scores, and latency for query expansion, vector search, full-text search, fusion, and reranking
2. WHEN the System completes retrieval, THE System SHALL calculate and log overlap metrics between vector search results and full-text search results
3. WHEN the System evaluates retrieval quality, THE System SHALL measure Recall@10 and nDCG@10 on a curated evaluation query set
4. WHEN the System runs evaluation comparisons, THE System SHALL compare baseline retrieval against multi-query expansion and reranking variants
5. WHEN the System stores telemetry data, THE System SHALL enable analysis of retrieval patterns by query archetype (heritage, amenity, highways, green belt)

### Requirement 17: Monitoring and Observability

**User Story:** As a system administrator, I want to monitor system health, query patterns, and quality metrics so that I can identify issues and optimize performance.

#### Acceptance Criteria

1. WHEN the System operates, THE System SHALL track and display query volume, average latency, error rate, and zero-result rate on a monitoring dashboard
2. WHEN the System processes documents, THE System SHALL track and display OCR quality distribution, processing throughput, and error types on a monitoring dashboard
3. WHEN the System detects high latency (p95 > 3 seconds), THE System SHALL send an alert to the administrator
4. WHEN the System detects database errors or storage quota warnings, THE System SHALL send an alert to the administrator
5. WHEN the System logs events, THE System SHALL include structured logging with timestamps, request IDs, and contextual information for debugging

### Requirement 18: API and Integration

**User Story:** As a developer, I want a well-documented REST API so that I can integrate the search system with other planning tools and workflows.

#### Acceptance Criteria

1. WHEN the System exposes API endpoints, THE System SHALL provide OpenAPI/Swagger documentation autogenerated from FastAPI route definitions
2. WHEN a client calls the search API, THE System SHALL accept query parameters for search text, filters (LPA, date range, appeal type, outcome), pagination (page, page_size), and sorting
3. WHEN a client calls the search API, THE System SHALL return JSON responses containing results array, metadata, pagination info, and query execution time
4. WHEN a client makes API requests, THE System SHALL require API key authentication and enforce rate limits per API key
5. WHEN the System receives invalid API requests, THE System SHALL return appropriate HTTP status codes (400 for bad requests, 401 for unauthorized, 429 for rate limit exceeded) with descriptive error messages


### Requirement 13: Topic Classification and Extraction

**User Story:** As a planning professional, I want appeal decisions automatically tagged with relevant topics (e.g., Green Belt, heritage, design, highways) so that I can discover patterns and filter by policy areas.

#### Acceptance Criteria

1. WHEN the System processes an appeal decision, THE Topic Classifier SHALL analyze the full text and assign relevant topics from a controlled vocabulary of planning policy areas
2. WHEN the Topic Classifier assigns topics, THE System SHALL use DeepSeek-V3 API with zero-shot classification to identify up to 10 relevant topics per decision
3. WHEN the System stores topic classifications, THE System SHALL label these fields as "AI-generated" in the database and user interface
4. WHEN a User filters search results by topic, THE Search Engine SHALL restrict results to decisions tagged with the specified topics
5. WHEN the System displays topic tags, THE System SHALL show confidence scores allowing users to assess classification reliability

### Requirement 14: Error Handling and Resilience

**User Story:** As a system administrator, I want the system to handle processing failures gracefully with retry logic and fallback mechanisms so that temporary issues don't block corpus processing.

#### Acceptance Criteria

1. WHEN the OCR Pipeline encounters a processing error, THE System SHALL retry the operation up to 3 times with exponential backoff before marking the document as failed
2. (DEFERRED TO POST-MVP) IF DeepSeek-OCR fails to process a document after 3 retries with exponential backoff, THEN THE System SHALL mark the document as failed, SHALL log detailed error information (PDF path, error message, retry count), and SHALL increment the ocr_failure_count metric. Fallback OCR (Tesseract) is deferred to post-MVP scope pending Week 1-2 quality validation results
3. WHEN the System encounters a corrupted or unreadable PDF, THE System SHALL log the error with document identifier and continue processing the next document in the batch
4. WHEN the Embedding Service fails to generate embeddings, THE System SHALL queue the document for retry and continue processing other documents
5. WHEN the System experiences database connection failures, THE System SHALL implement circuit breaker pattern to prevent cascading failures and alert the administrator
6. WHEN the System completes Week 1-2 OCR quality validation, THE administrator SHALL make a go/no-go decision: GO if table quality ≥80% and typed/scanned thresholds met, proceed with full corpus processing using DeepSeek-OCR only; NO-GO if table quality <80%, evaluate alternatives (Unstructured.io, AWS Textract for tables, or Tesseract fallback). This decision gate occurs before full batch processing begins to minimize wasted GPU costs

### Requirement 15: Retrieval Quality Evaluation

**User Story:** As a system administrator, I want to measure and track retrieval quality using standard metrics so that I can validate the system meets accuracy targets and identify areas for improvement.

#### Acceptance Criteria

1. WHEN the System is deployed, THE System SHALL maintain an Evaluation Dataset containing at least 50 queries with expert-annotated relevant results
2. WHEN the System runs evaluation, THE System SHALL measure Recall@10 across the Evaluation Dataset and SHALL achieve a minimum score of 0.8
3. WHEN the System runs evaluation, THE System SHALL measure nDCG@10 across the Evaluation Dataset and SHALL achieve a minimum score of 0.75
4. WHEN the System completes evaluation, THE System SHALL generate a report showing per-query performance, aggregate metrics, and comparison to previous evaluation runs
5. WHEN evaluation metrics fall below target thresholds, THE System SHALL alert the administrator and log potential causes (e.g., embedding model changes, chunking strategy changes)

### Requirement 16: User Feedback and Continuous Improvement

**User Story:** As a planning professional, I want to provide feedback on search result relevance so that the system can learn and improve over time.

#### Acceptance Criteria

1. WHEN a User views search results, THE System SHALL provide thumbs-up/thumbs-down buttons for each result allowing users to rate relevance
2. WHEN a User rates a result, THE System SHALL store the feedback with query text, result identifier, rating, timestamp, and optional comment
3. WHEN the System accumulates user feedback, THE System SHALL generate weekly reports showing queries with low satisfaction rates (>30% thumbs-down)
4. WHEN the System identifies low-performing queries, THE System SHALL add these queries to the Evaluation Dataset for systematic improvement
5. WHEN a User clicks "Report Issue" on a result, THE System SHALL capture the issue description, result context, and user contact information for administrator review

### Requirement 17: Cost Monitoring and Budget Management

**User Story:** As a system administrator, I want to track processing and operational costs in real-time so that I can stay within budget and optimize resource usage.

#### Acceptance Criteria

1. WHEN the OCR Pipeline processes documents, THE System SHALL track GPU usage time in hours, calculate costs based on Thunder Compute pricing ($0.66/hour for A100), and SHALL update cumulative_ocr_cost metric in real-time. Expected total: $48-63 for 720,000 pages (72-96 hours)
2. WHEN the System makes API calls to DeepSeek-V3 for topic extraction, THE System SHALL track token usage per chunk (limit: 500 chars per prompt), calculate costs based on API pricing (~$0.001/request), and SHALL estimate total cost <$10 for 72,000 documents
3. WHEN the System operates, THE System SHALL display cumulative monthly costs on the monitoring dashboard broken down by component (OCR, embeddings, API calls, storage, compute)
4. IF cumulative MVP costs exceed $48 (80% of $60 target for OCR processing), THEN THE System SHALL send a warning alert to the administrator with cost breakdown and projection
5. IF cumulative MVP costs exceed $63 (maximum OCR budget), THEN THE System SHALL pause non-critical processing (topic extraction with DeepSeek-V3 API) and SHALL alert the administrator immediately
6. WHEN the DigitalOcean credit expiration date approaches within 2 weeks (calculated from credit activation date + 6 weeks), THE System SHALL send a critical alert to the administrator to migrate to paid tier, optimize costs, or extend credit
7. WHEN the System tracks monthly post-MVP costs, THE System SHALL monitor cumulative spending across: DigitalOcean Droplet $12-24/month (2GB RAM), DigitalOcean Managed Postgres $15-30/month (after Supabase free tier exhausted), Ongoing OCR (new decisions) $1-2/month, Storage (Dropbox or DO Spaces) $0-5/month, Target: ≤$61/month total. IF monthly costs exceed $50, THEN THE System SHALL alert the administrator

### Requirement 18: Incremental Validation Gates

**User Story:** As a system administrator, I want validation checkpoints between processing batches so that I can verify quality before committing resources to process the entire corpus.

#### Acceptance Criteria

1. WHEN the System completes the first batch of 1,000 documents, THE System SHALL pause processing and require administrator approval before proceeding to the next batch
2. WHEN the System pauses for validation, THE System SHALL generate a validation report showing OCR quality distribution, processing success rate, embedding generation success rate, and sample results
3. WHEN the administrator reviews the validation report, THE System SHALL provide options to proceed with next batch, adjust processing parameters, or halt processing
4. WHEN the System completes every 10,000 documents, THE System SHALL generate an interim quality report and check that aggregate metrics remain above Quality Thresholds
5. IF interim quality metrics fall below thresholds (OCR accuracy <90%, processing success rate <95%), THEN THE System SHALL pause processing and alert the administrator

### Requirement 19: Citation Accuracy and Verification

**User Story:** As a planning professional, I want citation anchors to link accurately to the correct location in source documents so that I can trust the system and verify information quickly.

#### Acceptance Criteria

1. WHEN the System creates a Citation Anchor, THE System SHALL verify that the page number and paragraph number correspond to actual content in the source PDF
2. WHEN the System generates Chunks, THE System SHALL preserve sufficient context (document title, section heading) to enable accurate citation reconstruction
3. WHEN a User clicks a Citation Anchor, THE System SHALL open the PDF at the exact page and SHALL highlight the relevant paragraph if technically feasible
4. WHEN the System stores Citation Anchors, THE System SHALL include character offsets within the page to enable precise location even if paragraph numbering is ambiguous
5. WHEN the System detects citation inconsistencies during processing (e.g., page number exceeds document length), THE System SHALL log a warning and attempt to correct the citation using heuristics

### Requirement 20: Testing Strategy and Quality Assurance

**User Story:** As a developer, I want comprehensive automated tests covering core functionality so that I can deploy changes confidently without breaking existing features.

#### Acceptance Criteria

1. WHEN the System is developed, THE System SHALL include unit tests covering OCR processing, chunking logic, embedding generation, and search ranking with minimum 80% code coverage
2. WHEN the System is developed, THE System SHALL include integration tests covering end-to-end workflows (document upload → OCR → chunking → embedding → search → results)
3. WHEN the System runs tests, THE System SHALL complete the full test suite in under 5 minutes to enable rapid development iteration
4. WHEN the System deploys to production, THE System SHALL require all tests to pass and SHALL block deployment if any tests fail
5. WHEN the System is modified, THE System SHALL run automated tests on every commit using continuous integration to catch regressions early


### Requirement 21: Incremental Document Updates

**User Story:** As a system administrator, I want to process new appeal decisions daily so that the search system stays current with recently published decisions.

#### Acceptance Criteria

1. WHEN the System runs daily processing, THE System SHALL download new appeal decisions from PINS published in the last 24 hours
2. WHEN the System identifies new documents, THE System SHALL spin up Thunder Compute GPU instance, process documents through OCR, and shut down the GPU instance to minimize costs
3. WHEN the System completes daily OCR processing, THE System SHALL run chunking and embedding generation on the DigitalOcean Droplet using CPU
4. WHEN the System processes new documents, THE System SHALL update the database with new chunks, embeddings, metadata, and topics without disrupting search service availability
5. WHEN daily processing completes, THE System SHALL generate a processing report showing documents processed, success rate, OCR quality scores, and total GPU cost for the day
