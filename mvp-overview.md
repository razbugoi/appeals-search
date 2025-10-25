# Appeals Semantic Search — MVP Overview

Document date: 22 Oct 2025
Last updated: 22 Oct 2025

This document defines the minimum viable product (MVP) to deliver trustworthy, efficient semantic search over Planning Inspectorate (PINS) appeal decisions. It consolidates choices and trade‑offs from project documents and the DeepSeek‑OCR analysis, and provides a concrete implementation plan with schema, pipeline, evaluation, and compliance measures.

**Key Context:**
- Existing corpus: 72,000 decision PDFs already downloaded (covering appeals through June 30, 2025)
- PDF location: Dropbox folder `/Users/razbugoi/Here Dropbox/Raz Bugoi/appeals-downloader/decisions`
- Metadata: Existing `appeal_cases` table in Supabase with 46+ fields
- Available credits: $150 DigitalOcean credit (expires in 6 weeks)

---

## 1) Goals, Non‑Goals, and Success Criteria

### Goals (MVP)
- Make 72,000 existing PINS appeal decisions (2020-June 2025) searchable by meaning and filters (LPA, date, decision, development type, procedure).
- Provide high‑precision result snippets with links and paragraph anchors back to the original decision PDFs.
- Ground trust via full citations (case ref, paragraph, page) and transparency flags for any AI‑derived fields.
- Achieve baseline retrieval quality validated with an offline evaluation set (recall@10 ≥ 0.8 on core topics; nDCG@10 ≥ 0.75 across the benchmark).
- Keep costs low via batch OCR and simple, reliable serving infra (target: <$100 total for MVP).

### Non‑Goals (MVP)
- No LLM answer synthesis in the UI (RAG answering deferred). The MVP ships "search + facets + citations + anchors."
- No query expansion or complex re‑ranking at launch beyond a lightweight reranker.
- No integration with broader planning datasets (local plans, designations) beyond what is needed for filters.
- No 24/7 GPU serving; OCR runs in scheduled batches.
- No document fetching from PINS portal (use existing 72k PDFs); post-MVP will add incremental fetching for decisions after June 30, 2025.
- No privacy masking (PINS has already redacted sensitive data pre-publication); simple "Report Issue" button for edge cases.

### Success Criteria
- Users find correct decisions quickly using natural queries and filters (measured through task completion in user tests and offline metrics).
- Every result shows source, anchor, and OCR quality indicator.
- System operates within budget: <$100 total for MVP (OCR + initial hosting covered by DigitalOcean credit).
- DeepSeek-OCR quality validated: ≥95% of typed PDFs with quality ≥0.85; ≥80% of scanned PDFs with quality ≥0.75; tables preserved correctly.

---

## 2) Scope for MVP

### In Scope
- Corpus: 72,000 existing PINS appeal decisions (2020–June 2025) already downloaded in Dropbox; typed and scanned PDFs.
- OCR/Extraction: DeepSeek‑OCR (batch on Thunder Compute A100) → Markdown with structural fidelity; quality validation critical for tables.
- Storage: Markdown files stored in Dropbox (alongside PDFs); chunk text and embeddings stored in Supabase database.
- Indexing: Markdown‑aware chunking respecting document structure (headings, paragraphs, tables); embeddings (BGE-base-en-v1.5) + lexical index (Postgres full-text); lightweight reranker (bge-reranker-base).
- Metadata: Import existing `appeal_cases` table (46 fields) from current Supabase into new Supabase project.
- Search UI: Query box, facets (LPA, date, decision, development type, procedure), snippets with anchors, "view original," "report issue" button.
- Compliance: OGL attribution, AI transparency indicators (mark topic classifications), human feedback path via "report issue."
- Evaluation: 30-50 canonical queries with ground truth; offline metrics pipeline with stored results.

### Out of Scope (MVP)
- LLM answer generation, query expansion, large‑scale analytics dashboards, historical (10 year) full backfill, policy linkage graphs.
- Document fetching from PINS portal (deferred to post-MVP for decisions after June 30, 2025).
- Privacy masking UI (PINS pre-publication redaction assumed sufficient).
- Fallback OCR paths (validate DeepSeek-OCR quality first; add fallbacks only if needed).

---

## 3) Architecture Overview and Rationale

### Decoupled Processing + Serving

```
Data Layer:
├── Existing PDFs: Dropbox folder (72k decisions, 2020–June 2025)
├── Metadata: Supabase appeal_cases table (46 fields, 72k rows)
└── Filenames: {case_ref}_{decision_date}_{outcome}.pdf (DO NOT CHANGE)

OCR Layer (one-time batch):
├── Thunder Compute A100 ($0.66/hour) for initial 720k pages
├── DeepSeek‑OCR 3B (MIT) with quality validation
├── Output: Markdown stored in Dropbox + quality metrics
└── Duration: 3-4 days (72-96 hours); Cost: $48-63

Indexing Layer:
├── Markdown‑aware chunking (respect headings, paragraphs, tables)
├── Embeddings: BGE-base-en-v1.5 → Supabase pgvector (free tier for MVP)
├── Lexical: Postgres full‑text (tsvector) for BM25‑like ranking
├── Topic extraction: DeepSeek-V3 API (controlled vocabulary)
└── Reranker: bge‑reranker‑base (cross‑encoder) for top-100→top-10

Serving Layer (real‑time):
├── Backend: FastAPI on DigitalOcean Droplet (covered by $150 credit)
├── Frontend: Next.js (React) on same Droplet
└── Database: Supabase free tier (MVP) → DigitalOcean Managed Postgres (production)
```

Rationale:
- **Use existing assets**: 72k PDFs already downloaded; leverage Dropbox storage already in use.
- **Batch OCR keeps serving costs zero**: One-time processing on cheap GPU ($48-63 total); no ongoing OCR costs for MVP.
- **Markdown preserves document structure**: Tables, headings, paragraphs maintained for better chunking and citations.
- **Single database simplicity**: Supabase (Postgres + pgvector + full-text) reduces operational complexity vs multi-store designs.
- **Hybrid retrieval for legal text**: Lexical search for names/policies/case refs + vector search for reasoning/semantic queries.
- **Leverage DigitalOcean credit**: $150 covers 3-6 months of hosting after MVP, giving runway before costs kick in.
- **Clean separation for MVP**: New Supabase project isolates MVP development from existing data; easy migration path to production DB later.

### Key Technology Choices

| Component | Choice | Rationale |
|-----------|--------|-----------|
| **OCR** | DeepSeek-OCR 3B (MIT) on Thunder Compute A100 | Native Markdown output, 97% accuracy on legal docs, $0.66/hour GPU cost |
| **Embeddings** | BGE-base-en-v1.5 (BAAI) | Strong on English legal/formal text; can swap to E5-base-v2 if needed during pilot |
| **Vector Store** | Supabase pgvector (Postgres 15+) | Free tier for MVP; integrated with auth/APIs; HNSW index for scale |
| **Lexical Search** | Postgres full-text (tsvector, ts_rank) | BM25-like ranking built-in; good for case refs, LPAs, policy terms |
| **Reranker** | bge-reranker-base | Cross-encoder for top-100→top-10; aligns with BGE embedding ecosystem |
| **Topic Extraction** | DeepSeek-V3 API | Cost-effective LLM for zero-shot classification; controlled vocabulary |
| **Storage** | Dropbox (PDFs + Markdown) | Already in use; 72k PDFs already stored; simple filesystem/API access |
| **Database** | Supabase (MVP) → DigitalOcean Managed Postgres (Production) | Free tier for pilot; easy migration path |
| **Backend** | FastAPI (Python 3.11+) | Fast development; async support; OpenAPI docs |
| **Frontend** | Next.js 14+ (React, TypeScript) | SSR for SEO; API routes; good DX |
| **Hosting** | DigitalOcean Droplet (2GB RAM) | Covered by $150 credit; simple deployment |
| **CI/CD** | GitHub Actions | Free for public repos; Docker builds; automated tests |

**Note on Technology Flexibility:**
- Embedding model can be swapped during Week 1-2 pilot based on retrieval quality tests.
- Reranker is modular; can test alternatives (e.g., ms-marco-MiniLM) if bge-reranker has latency issues.
- Orchestration starts simple (Python scripts); can add Celery/Prefect if batch job complexity increases.

---

## 4) Data Sources and Licensing

### Existing Data Assets (MVP)
- **PDFs**: 72,000 decision letters already downloaded in Dropbox folder `/Users/razbugoi/Here Dropbox/Raz Bugoi/appeals-downloader/decisions`
  - Coverage: Appeals decided through June 30, 2025
  - Format: `{case_number}_{decision_date}_{outcome}.pdf` (e.g., `3366844_2025-06-30_Allowed.pdf`)
  - **DO NOT RENAME FILES** - case_number extraction depends on this structure
- **Metadata**: Existing Supabase `appeal_cases` table with 46 fields including:
  - Core: `case_number`, `lpa_name`, `decision`, `decision_date`, `procedure`, `development_type`
  - Site: `site_address`, `area_of_site_in_hectares`, `number_of_residences`
  - Context: `site_green_belt`, `in_ca_relates_to_ca`, `is_flooding_an_issue`, `is_the_site_within_an_aonb`
  - Process: `download_status`, `decision_document_path`, `created_at`, `updated_at`

### Licensing and Attribution
- **Open Government Licence (OGL)**: All PINS data is published under OGL; attribution required
- **Storage**: Maintain provenance metadata (original URL, download date, PDF SHA-256 hash)
- **Display**: Include OGL attribution in UI footer and "About" page; link to source documents
- **Privacy**: PINS has pre-redacted sensitive personal data; assume sufficient for publication compliance

---

## 5) Ingestion and Processing Pipeline

### MVP Pipeline (72k Existing PDFs)

**Phase 1: Setup (Week 1)**
1. **Metadata Import**
   - Export `appeal_cases` table from existing Supabase (CSV or pg_dump)
   - Create new Supabase project for MVP
   - Import 72k rows into new `appeal_cases` table
   - Validate: all case_numbers match PDF filenames

2. **GPU Instance Setup**
   - Provision Thunder Compute A100 instance (Ubuntu 22.04, CUDA 11.8)
   - Install dependencies: Python 3.12, PyTorch 2.6, Transformers 4.46, Flash-Attention 2.7.3
   - Clone DeepSeek-OCR repository
   - Test on 5 sample PDFs (typed, scanned, with tables)

**Phase 2: Batch OCR Processing (Week 1-2)**

3. **PDF Upload to GPU Instance**
   - Option A: Mount Dropbox folder via API or rclone
   - Option B: Upload batch of PDFs to GPU instance storage
   - Organize by batches of 5,000 PDFs for progress tracking

4. **OCR & Conversion (Batch Process)**
   ```python
   for pdf_file in dropbox_folder.glob('*.pdf'):
       # Extract case_number from filename
       case_number = pdf_file.stem.split('_')[0]  # e.g., "3366844_2025-06-30_Allowed" → "3366844"

       # Run DeepSeek-OCR
       markdown, quality_score = deepseek_ocr(
           pdf_path=pdf_file,
           compression='x10',
           base_size=1024,
           image_size=640
       )

       # Validate output quality
       quality_metrics = validate_ocr_quality(pdf_file, markdown)

       # Save Markdown to Dropbox (alongside PDF)
       markdown_path = f"{case_number}_{decision_date}_{outcome}.md"
       save_to_dropbox(markdown_path, markdown)

       # Store metadata in database
       upsert_document_record(
           case_number=case_number,
           pdf_sha256=compute_hash(pdf_file),
           markdown_sha256=compute_hash(markdown),
           ocr_quality=quality_metrics['score'],
           ocr_engine='deepseek-ocr-3b',
           pipeline_version='2025.10-mvp1'
       )
   ```
   - Duration: 3-4 days for 72k PDFs × 10 pages = 720k pages
   - Cost: 72-96 hours × $0.66/hour = **$48-63**

**Phase 3: Quality Validation (Week 1-2)**

5. **OCR Quality Checks**
   - **Automated Validation** (run on all 72k documents):
     ```python
     def validate_ocr_quality(pdf_path, markdown_output):
         metrics = {}

         # A) Character count sanity check
         page_count = get_pdf_page_count(pdf_path)
         expected_chars = page_count * 1500  # ~1500 chars/page conservative
         actual_chars = len(markdown_output)
         metrics['char_ratio'] = actual_chars / expected_chars
         # Flag if <0.5 (missing content) or >2.0 (OCR artifacts)

         # B) Table detection
         metrics['has_tables'] = '|' in markdown_output and '---' in markdown_output

         # C) Paragraph structure
         paragraphs = markdown_output.split('\n\n')
         metrics['paragraph_count'] = len(paragraphs)

         # D) Suspicious patterns (OCR failures)
         suspicious_patterns = [
             r'[█▓▒░]{3,}',  # Block characters
             r'[^a-zA-Z0-9\s\.\,\;\:\-\(\)\'\"]{10,}',  # Long runs of symbols
             r'(\w)\1{5,}',  # Repeated characters (aaaaa)
         ]
         metrics['has_artifacts'] = any(
             re.search(p, markdown_output) for p in suspicious_patterns
         )

         # E) Overall quality score
         score = 1.0
         if metrics['char_ratio'] < 0.5 or metrics['char_ratio'] > 2.0:
             score *= 0.5
         if metrics['has_artifacts']:
             score *= 0.5
         if metrics['paragraph_count'] < 3:
             score *= 0.7

         metrics['score'] = score
         return metrics
     ```

   - **Manual Spot Checks** (sample 50 documents):
     - 20 typed PDFs (recent decisions)
     - 15 scanned PDFs (older decisions)
     - 10 PDFs with tables (conditions, site details)
     - 5 PDFs with complex layouts (multi-column, footnotes)

   - **Success Criteria**:
     - ≥95% of typed PDFs: quality score ≥0.85
     - ≥80% of scanned PDFs: quality score ≥0.75
     - Tables preserved correctly in Markdown format
     - Headings identified (`# Main Issues`, `## Inspector's Reasoning`)

**Phase 4: Chunking & Indexing (Week 2-3)**

6. **Markdown-Aware Chunking**
   ```python
   def chunk_markdown_document(markdown, case_number):
       chunks = []

       # Parse Markdown structure
       sections = split_by_headings(markdown)  # Respect # ## ### hierarchy

       for section_idx, (heading, section_text) in enumerate(sections):
           paragraphs = split_paragraphs(section_text)

           for para_idx, paragraph in enumerate(paragraphs):
               # Skip very short paragraphs (likely page numbers/headers)
               if len(paragraph.strip()) < 50:
                   continue

               # Detect tables
               has_table = '|' in paragraph and '---' in paragraph

               # Estimate page number (rough heuristic from position)
               approx_page = estimate_page_from_position(para_idx, sections)

               # Create anchor: case_number:page:para_index
               anchor = f"{case_number}:{approx_page}:{para_idx}"

               chunks.append({
                   'case_number': case_number,
                   'text': paragraph,
                   'section_heading': heading,
                   'has_table': has_table,
                   'source_page': approx_page,
                   'para_index': para_idx,
                   'anchor': anchor
               })

       return chunks
   ```

7. **Topic Extraction (DeepSeek-V3 API)**
   ```python
   CONTROLLED_VOCABULARY = [
       'design', 'materials', 'heritage', 'highways', 'living_conditions',
       'green_belt', 'grey_belt', 'character_appearance', 'landscape', 'noise', 'parking', 'trees',
       'flooding', 'contamination', 'ecology', 'archaeology'
   ]

   def extract_topics(chunk_text):
       prompt = f"""Classify this planning appeal paragraph into relevant topics.

       Topics: {', '.join(CONTROLLED_VOCABULARY)}

       Paragraph: {chunk_text[:500]}...  # Limit to 500 chars for API cost

       Return only JSON: {{"topics": ["topic1", "topic2"], "confidence": 0.85}}
       """
       response = call_deepseek_v3_api(prompt, temperature=0)
       parsed = json.loads(response)
       return parsed['topics'], parsed['confidence']
   ```

8. **Embedding Generation (BGE-base-en-v1.5)**
   ```python
   from sentence_transformers import SentenceTransformer

   model = SentenceTransformer('BAAI/bge-base-en-v1.5')

   for chunk in chunks:
       embedding = model.encode(chunk['text'])
       store_embedding(
           chunk_id=chunk['id'],
           model='bge-base-en-v1.5',
           dim=768,
           embedding=embedding.tolist()
       )
   ```

9. **Lexical Indexing (Postgres Full-Text)**
   ```sql
   -- Update tsvector column for full-text search
   UPDATE chunks
   SET tsv = to_tsvector('english', text)
   WHERE chunk_id = $1;
   ```

**Phase 5: Idempotency & Versioning**

10. **Track Processing State**
    - PDF hash (SHA-256) to detect if source changed
    - Markdown hash to detect if OCR output changed
    - Pipeline version ('2025.10-mvp1') to trigger re-indexing if logic changes
    - `index_jobs` table tracks success/failure per case_number

### Quality Signals Captured per Chunk
- `ocr_quality` (0–1 float): From automated validation
- `source_page` (int): Estimated page number
- `para_index` (int): Paragraph sequence in document
- `section_heading` (text): Parent heading from Markdown
- `has_table` (boolean): Markdown table detected in chunk
- `extraction_path` (enum): 'deepseek' (fallback paths deferred to post-MVP)
- `pipeline_version` (text): '2025.10-mvp1'
- `model_ids` (jsonb): `{"ocr": "deepseek-ocr-3b", "embedding": "bge-base-en-v1.5"}`

---

## 6) Data Model (Proposed Schema)

**Supabase (Postgres 15+ with pgvector extension)**

The schema integrates the existing `appeal_cases` table with new tables for OCR processing and search indexing.

```sql
-- Import existing appeal_cases table (46 fields) from current Supabase
-- This table already exists with 72k rows; key fields used for search:
CREATE TABLE appeal_cases (
  case_number                      TEXT PRIMARY KEY,
  type_of_casework                 TEXT,
  lpa_name                         TEXT NOT NULL,
  ons_local_authority_code         TEXT,
  lpa_decision_date                DATE,
  received_date                    DATE,
  valid_date                       DATE,
  start_date                       DATE,
  decision_date                    DATE,
  decision                         TEXT,  -- Allowed, Dismissed, Split, etc.
  inspector_name                   TEXT,
  procedure                        TEXT,  -- Written representations, Hearing, Inquiry
  development_type                 TEXT,
  appeal_type_reason               TEXT,
  reason_for_the_appeal            TEXT,
  type_detail                      TEXT,
  jurisdiction                     TEXT,
  link_status                      TEXT,
  lead_case                        TEXT,
  appellant                        TEXT,
  agent                            TEXT,
  site_address                     TEXT,
  area_of_site_in_hectares         NUMERIC,
  floor_space_in_square_metres     NUMERIC,
  number_of_residences             INT,
  lpa_application_reference        TEXT,
  site_green_belt                  BOOLEAN,
  agricultural_holding             BOOLEAN,
  development_affect_setting_of_listed_building BOOLEAN,
  historic_building_grant_made     BOOLEAN,
  in_ca_relates_to_ca              BOOLEAN,
  is_flooding_an_issue             BOOLEAN,
  is_the_site_within_an_aonb       BOOLEAN,
  is_site_within_an_sssi           BOOLEAN,
  redetermined                     BOOLEAN,
  bespoke                          BOOLEAN,
  date_recovered                   DATE,
  date_not_recovered_or_derecovered DATE,
  call_in_date                     DATE,
  costs_applied_for_indicator      TEXT,
  enforcement_grounds_count        INT,
  enforcement_grounds              TEXT,
  decision_document_path           TEXT,  -- Path to PDF in Dropbox
  created_at                       TIMESTAMPTZ DEFAULT now(),
  updated_at                       TIMESTAMPTZ DEFAULT now(),
  download_status                  TEXT,
  download_attempts                INT,
  last_checked_at                  TIMESTAMPTZ,
  next_check_at                    TIMESTAMPTZ,
  last_error                       TEXT,
  status_details                   JSONB,
  manual_review                    BOOLEAN,
  manual_review_reason             TEXT
);

CREATE INDEX idx_appeal_cases_lpa ON appeal_cases(lpa_name);
CREATE INDEX idx_appeal_cases_decision ON appeal_cases(decision);
CREATE INDEX idx_appeal_cases_decision_date ON appeal_cases(decision_date);
CREATE INDEX idx_appeal_cases_procedure ON appeal_cases(procedure);

-- Documents (immutable artifacts by hash)
CREATE TABLE documents (
  doc_id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  case_number        TEXT REFERENCES appeal_cases(case_number) ON DELETE CASCADE,
  pdf_sha256         TEXT NOT NULL,
  pdf_path           TEXT NOT NULL,  -- Dropbox path: {case_number}_{date}_{outcome}.pdf
  markdown_path      TEXT,            -- Dropbox path: {case_number}_{date}_{outcome}.md
  markdown_sha256    TEXT,
  retrieved_at       TIMESTAMPTZ NOT NULL,
  mime_type          TEXT DEFAULT 'application/pdf'
);

CREATE INDEX idx_documents_case_number ON documents(case_number);

-- OCR Processing metadata per document
CREATE TABLE ocr_processing (
  ocr_id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  doc_id             UUID REFERENCES documents(doc_id) ON DELETE CASCADE,
  ocr_engine         TEXT NOT NULL DEFAULT 'deepseek-ocr-3b',
  compression_mode   TEXT DEFAULT 'x10',
  ocr_quality        REAL CHECK (ocr_quality BETWEEN 0 AND 1),
  char_ratio         REAL,  -- actual_chars / expected_chars
  has_tables         BOOLEAN,
  paragraph_count    INT,
  has_artifacts      BOOLEAN,
  pipeline_version   TEXT NOT NULL DEFAULT '2025.10-mvp1',
  processed_at       TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_ocr_processing_doc_id ON ocr_processing(doc_id);
CREATE INDEX idx_ocr_processing_quality ON ocr_processing(ocr_quality);

-- Chunked units for retrieval (paragraph/section/table)
CREATE TABLE chunks (
  chunk_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  case_number        TEXT NOT NULL REFERENCES appeal_cases(case_number) ON DELETE CASCADE,
  doc_id             UUID REFERENCES documents(doc_id) ON DELETE CASCADE,
  source_page        INT,
  para_index         INT,
  section_heading    TEXT,
  has_table          BOOLEAN DEFAULT FALSE,
  text               TEXT NOT NULL,
  ocr_quality        REAL,
  anchor             TEXT UNIQUE,    -- e.g., case_number:page:para
  created_at         TIMESTAMPTZ DEFAULT now(),
  tsv                tsvector        -- Full-text search vector
);

CREATE INDEX idx_chunks_case_number ON chunks(case_number);
CREATE INDEX idx_chunks_tsv ON chunks USING GIN(tsv);
CREATE INDEX idx_chunks_anchor ON chunks(anchor);

-- Embeddings for chunks (multiple models supported)
CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE embeddings (
  chunk_id           UUID REFERENCES chunks(chunk_id) ON DELETE CASCADE,
  model              TEXT NOT NULL DEFAULT 'bge-base-en-v1.5',
  dim                INT NOT NULL DEFAULT 768,
  embedding          VECTOR(768) NOT NULL,
  created_at         TIMESTAMPTZ DEFAULT now(),
  PRIMARY KEY (chunk_id, model)
);

-- Use HNSW index for better performance at scale (Supabase supports this)
CREATE INDEX idx_embeddings_hnsw ON embeddings
USING hnsw (embedding vector_cosine_ops)
WITH (m = 16, ef_construction = 64);

-- Controlled vocabulary for topics/reasons
CREATE TABLE topics (
  topic_key          TEXT PRIMARY KEY,  -- e.g., 'design', 'materials', 'heritage', 'highways'
  description        TEXT
);

CREATE TABLE chunk_topics (
  chunk_id           UUID REFERENCES chunks(chunk_id) ON DELETE CASCADE,
  topic_key          TEXT REFERENCES topics(topic_key),
  confidence         REAL,
  PRIMARY KEY (chunk_id, topic_key)
);

-- Indexing jobs for idempotency and traceability
CREATE TABLE index_jobs (
  job_id             UUID PRIMARY KEY,
  case_ref           TEXT,
  started_at         TIMESTAMPTZ,
  finished_at        TIMESTAMPTZ,
  status             TEXT CHECK (status IN ('queued','running','succeeded','failed')),
  pipeline_version   TEXT,
  notes              TEXT
);
```

Notes:
- Store both PDF and produced Markdown as immutable artifacts with hashes.
- Per‑chunk anchor enables “jump to paragraph” and stable citations.
- Support multiple embedding models concurrently with side‑by‑side evaluation.

---

## 7) Retrieval Pipeline (Serving)

1) Accept query + facet filters.
2) Retrieve top‑N by hybrid search:
   - Lexical: Postgres full‑text (ts_rank/ts_rank_cd) on `chunks.tsv`.
   - Vector: ANN via pgvector on `embeddings.embedding` for chosen model.
   - Merge: Weighted union (e.g., reciprocal rank fusion) of lexical and vector candidates.
3) Rerank top 100 with cross‑encoder; return top 10.
4) Enrich with anchors, metadata, and OCR quality flag; render snippets and “view original.”

Justification:
- Hybrid improves recall for names/policies while maintaining semantic matching for reasoning.
- Lightweight reranker boosts first‑page precision without large latency or cost.

---

## 8) API and Frontend

### Backend (FastAPI)
- `GET /search`: params `q`, `lpa`, `date_from`, `date_to`, `decision`, `procedure`, `development_type`, `k=10`.
- `GET /cases/{case_ref}`: metadata, document links, sections.
- `GET /documents/{doc_id}`: artifact metadata; signed URL for original.
- `POST /feedback`: report issue, flag incorrect OCR or metadata.
- Auth: start open; add rate limiting and API key if exposed publicly.

Response example (trimmed):
```json
{
  "query": "materials in Westminster",
  "results": [
    {
      "case_ref": "3343120",
      "snippet": "…the choice of materials would harm the…",
      "anchor": "3343120:7:3",
      "ocr_quality": 0.92,
      "decision": "Dismissed",
      "date": "2024-03-15",
      "lpa": "Westminster",
      "score": 0.84,
      "source_url": "https://…/3343120.pdf"
    }
  ]
}
```

### Frontend (Next.js)
- Search bar + selected filters visible.
- Results list with: snippet, case meta, anchor link, quality badge, “view original,” “report issue.”
- Facets: LPA, decision, date range, development type, procedure.
- Privacy masking toggle (names/addresses masked by default); clear label when AI‑derived fields are displayed.

---

## 9) Evaluation and QA

### Offline Benchmark
- 30–50 canonical planning queries spanning: design/materials/heritage/highways/living conditions/green belt/grey belt.
- Ground truth: curated sets of relevant paragraphs with case_refs and anchors, created with planner input.

### Metrics and Targets (MVP)
- Recall@10 ≥ 0.80; nDCG@10 ≥ 0.75 across the suite.
- Reranker improves first‑page precision by ≥ 10% over hybrid w/o rerank.
- OCR quality: ≥ 95% of chunks with `ocr_quality ≥ 0.85` for typed; ≥ 80% for scanned.

### Procedure
- Fix seed corpus and model versions; run evaluation on every pipeline change; store results in `eval_runs` table + dashboard.
- Error analysis categories: wrong topic, wrong jurisdiction/time, overly generic matches, OCR fragmentation, missing synonyms.

---

## 10) Compliance, Privacy, and Transparency

### Privacy Approach (Simplified for MVP)
- **No automatic masking**: PINS has pre-redacted sensitive personal data before publication under GDPR requirements
- **Assumption**: Published documents are compliant with UK GDPR; we are republishing public data
- **"Report Issue" button**: Users can flag privacy concerns; handle reactively if edge cases arise
- **Rationale**: Simplifies MVP; avoids complex PII detection engineering; aligns with "republishing public data" model

### Open Government Licence (OGL) Attribution
- Display OGL attribution in UI footer: "Data © Planning Inspectorate, licensed under Open Government Licence"
- Link to source documents (PDF in Dropbox) for every result
- "About" page explains data sources and licensing

### AI Transparency (PINS AI Guidance Compliance)
- **Mark AI-generated fields**: Topic classifications labeled as "AI-classified" with transparency indicator
- **Provide citations**: Every search result links to source paragraph with anchor (case_number:page:para)
- **No AI answer generation in MVP**: Search results show original text snippets (no LLM summarization)
- **Clear labeling**: When DeepSeek-V3 classifies topics, UI shows "Topics suggested by AI" disclaimer

### Data Retention & User Rights
- Store only necessary data for search functionality
- Provide email contact for data removal requests (though data is already public)
- Log aggregated analytics only (query patterns, click-through rates); no personal identifiers

### Logging & Monitoring
- Access logs: Query text, filters, timestamp (no IP addresses stored long-term)
- Aggregated metrics: Popular queries, zero-result queries, OCR quality distribution
- Security: Rate limiting on API; basic authentication for admin endpoints

---

## 11) Operations and Cost

### Batch OCR (One-Time for MVP)

| Item | Specification | Cost |
|------|---------------|------|
| **Provider** | Thunder Compute A100 ($0.66/hour) | Primary choice |
| **Corpus** | 72,000 PDFs × 10 pages = 720,000 pages | One-time processing |
| **Performance** | ~200,000 pages/day on A100 40GB | 3-4 days total |
| **Duration** | 72-96 hours of GPU time | - |
| **Total Cost** | 72-96 hours × $0.66/hour | **$48-63** |
| **Ongoing** | No ongoing OCR for MVP | Deferred to post-MVP |

**Cost Breakdown:**
- Initial OCR processing: **$48-63** (one-time)
- Ongoing OCR (post-MVP): ~$1-2/month for new decisions after June 30, 2025

### Hosting (MVP)

| Component | Choice | Monthly Cost | Notes |
|-----------|--------|--------------|-------|
| **Database** | Supabase Free Tier | **$0** | 500MB storage, adequate for pilot |
| **App Hosting** | DigitalOcean Droplet (2GB RAM) | **$0** | Covered by $150 credit (6 weeks) |
| **Storage** | Dropbox (existing) | **$0** | Already in use for PDFs |
| **Domain** | Optional | $15/year | Not required for MVP |
| **Total MVP** | - | **$0/month** | Credit covers hosting |

**Post-MVP Monthly Costs (after credit expires):**

| Component | Choice | Monthly Cost |
|-----------|--------|--------------|
| **Database** | DigitalOcean Managed Postgres (1GB) | $15-30 |
| **App Hosting** | DigitalOcean Droplet (2GB RAM) | $12-24 |
| **Storage** | Dropbox or DO Spaces | $0-5 |
| **OCR (ongoing)** | Thunder Compute for new decisions | $1-2 |
| **Total** | - | **$28-61/month** |

### Cost Summary

**MVP Phase (Weeks 1-8):**
- OCR processing: $48-63 (one-time)
- Hosting: $0 (covered by DigitalOcean $150 credit)
- **Total MVP Cost: $48-63** ✅ *Under $100 budget*

**Post-MVP (Monthly):**
- Hosting + Database: $27-54/month
- Ongoing OCR: $1-2/month
- **Total: $28-61/month** ✅ *Within acceptable range*

**Credit Utilization:**
- $150 DigitalOcean credit covers ~3-6 months of hosting post-MVP
- **Must use within 6 weeks** (credit expiration)

### Observability & Monitoring

**Batch Processing:**
- Job counts and throughput (PDFs processed/hour)
- Failure rate and error categorization
- OCR quality distribution (histogram of scores)
- Progress dashboard (5,000 PDF batches)

**Serving (Real-Time):**
- Query latency (p50, p95, p99)
- Result click-through rate
- "Report issue" submissions
- Zero-result query rate
- Retrieval quality drift (eval metrics over time)

**Alerts:**
- Batch job failures (>5% error rate)
- Low OCR quality (>10% documents with quality <0.7)
- High query latency (p95 >2 seconds)
- Database connection errors
- Storage quota warnings (Supabase approaching 500MB limit)

---

## 12) Risks and Mitigations

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| **DeepSeek-OCR table quality insufficient** | Medium | High | **Week 1-2 validation critical**: Test on 50 PDFs with tables; if <80% quality, evaluate alternatives (Unstructured.io, AWS Textract for tables only) |
| **DeepSeek-OCR too new/unstable** | Low | Medium | Released Oct 20, 2025 (2 days ago); limited battle-testing. Store all Markdown in Dropbox as backup; can re-run with different OCR if needed |
| **GPU provider (Thunder Compute) unreliable** | Low | Medium | Have Lambda Labs A100 as backup ($1.29/hour); Markdown artifacts stored in Dropbox prevent need to re-run |
| **Supabase free tier too small** | Medium | Low | 500MB may be tight for 1-2M chunks. Monitor storage closely; migrate to DigitalOcean Managed Postgres if approaching limit (migration path documented) |
| **DigitalOcean credit expires before MVP complete** | High | Medium | **6-week deadline**; prioritize OCR processing in Week 1-2; complete hosting setup by Week 4 to maximize credit usage |
| **Retrieval quality poor on legal text** | Medium | High | Test BGE-base-en-v1.5 vs E5-base-v2 in Week 1-2 pilot; hybrid search (lexical + vector) reduces risk; reranker adds precision |
| **Dropbox API rate limiting** | Low | Low | Batch processing is not real-time sensitive; can implement backoff/retry logic |
| **Chunk anchor accuracy (page estimation)** | Medium | Medium | Page estimation from position is heuristic; validate on sample docs; accept "approximate page" in MVP; improve post-MVP |
| **Topic extraction cost (DeepSeek-V3 API)** | Low | Low | Limit prompt to 500 chars per chunk; estimated <$10 for 72k docs; acceptable |
| **Privacy edge cases (unredacted PII)** | Low | High | "Report Issue" button handles reactively; if systemic issue found, can add NER-based masking post-MVP (Presidio) |

---

## 13) Implementation Plan (8 Weeks)

### Week 1-2: Pilot & OCR Processing

**Setup:**
- Create new Supabase project; import `appeal_cases` table from existing Supabase (72k rows)
- Provision Thunder Compute A100 instance
- Install DeepSeek-OCR dependencies
- Set up Dropbox API access (or rclone mount)

**OCR Pilot (50 PDFs):**
- Sample 50 PDFs: 20 typed, 15 scanned, 10 with tables, 5 complex layouts
- Run DeepSeek-OCR validation (automated metrics + manual spot checks)
- **Critical go/no-go decision**: Table quality ≥80%? If not, evaluate fallback OCR
- Test embedding models: BGE-base-en-v1.5 vs E5-base-v2 (retrieval quality comparison)

**Full OCR Batch:**
- Process all 72k PDFs (720k pages) on Thunder Compute A100
- Duration: 3-4 days (72-96 hours)
- Cost: $48-63
- Store Markdown in Dropbox alongside PDFs
- Populate `documents` and `ocr_processing` tables

**Deliverables:**
- ✅ All 72k PDFs converted to Markdown
- ✅ OCR quality metrics captured and validated
- ✅ Embedding model chosen (BGE or E5)
- ✅ Topics vocabulary defined (14 topics)

### Week 3-4: Indexing & Search Backend

**Chunking:**
- Implement Markdown-aware chunking (respect headings, paragraphs, tables)
- Generate anchors (case_number:page:para_index)
- Populate `chunks` table (~1-2M rows)

**Indexing:**
- Generate embeddings (BGE-base-en-v1.5) for all chunks
- Populate `embeddings` table with HNSW index
- Update `tsv` column for full-text search (Postgres tsvector)
- Topic extraction with DeepSeek-V3 API (controlled vocabulary)

**Backend (FastAPI):**
- Implement hybrid retrieval (lexical + vector with RRF fusion, α=0.6)
- Add bge-reranker-base for top-100 → top-10
- Build endpoints:
  - `GET /search` (query, filters, k=10)
  - `GET /cases/{case_number}` (metadata, chunks, PDF link)
  - `POST /feedback` ("report issue")
- Rate limiting (100 requests/hour per IP)
- Basic API key auth for admin endpoints

**Deliverables:**
- ✅ 1-2M chunks indexed with embeddings and full-text
- ✅ Hybrid retrieval pipeline functional
- ✅ FastAPI backend deployed on DigitalOcean Droplet

### Week 5: UI & Evaluation

**Frontend (Next.js):**
- Search interface with query box
- Faceted filters (LPA, decision, date range, procedure, development type)
- Result cards: snippet, case metadata, anchor link, OCR quality badge, "view PDF", "report issue"
- "About" page with OGL attribution and data sources

**Evaluation:**
- Create 30-50 canonical queries with planner input
- Curate ground truth (relevant case_numbers + anchors per query)
- Run baseline metrics: Recall@10, nDCG@10
- Error analysis: categorize failures (wrong topic, wrong jurisdiction, overly generic)
- Iterate on chunking, RRF weights, reranker threshold

**Deliverables:**
- ✅ Functional search UI deployed
- ✅ Evaluation metrics meet targets (Recall@10 ≥0.8, nDCG@10 ≥0.75)
- ✅ "Report issue" workflow tested

### Week 6-7: Hardening & Testing

**Idempotency & Versioning:**
- Track PDF/Markdown hashes; only reprocess if source changes
- Pipeline version ('2025.10-mvp1') triggers re-indexing
- `index_jobs` table for traceability

**Testing:**
- Unit tests: chunking, RRF fusion, quality validation
- Integration tests: end-to-end retrieval (query → results)
- Load testing: 100 concurrent users, p95 latency <2s

**Security:**
- Secrets management (environment variables, no hard-coded keys)
- Rate limiting on public endpoints
- HTTPS/SSL setup (Let's Encrypt)

**Observability:**
- Logging: query text, filters, latency, click-through
- Monitoring dashboard: query volume, OCR quality distribution, zero-result rate
- Alerts: high latency, database errors, storage quota warnings

**Deliverables:**
- ✅ Automated tests passing (unit + integration)
- ✅ Load test: p95 latency <2s for 100 concurrent users
- ✅ Security hardened (rate limiting, HTTPS, secrets)
- ✅ Monitoring dashboard live

### Week 8: UAT & Release

**User Acceptance Testing:**
- Recruit 3-5 planning professionals (pre-recruited in Week 1)
- Test scenarios: find appeals by topic, filter by LPA/date, verify citations
- Capture feedback: usability, relevance, missing features

**Documentation:**
- Developer runbook (setup, deployment, troubleshooting)
- User guide (how to search, interpret results, report issues)
- API documentation (OpenAPI/Swagger autogenerated from FastAPI)

**Release:**
- Final DoD checklist review (see Section 16)
- Deploy to production (DigitalOcean Droplet with $150 credit)
- Announce to stakeholders; collect initial user feedback

**Deliverables:**
- ✅ UAT completed with positive feedback
- ✅ Documentation published
- ✅ MVP live and accessible

---

## 14) Bill of Materials

| Category | Component | Version/Spec | License/Cost |
|----------|-----------|--------------|--------------|
| **Languages** | Python | 3.12+ | Open Source |
| | Node.js | 20+ | Open Source |
| | TypeScript | 5+ | Open Source |
| **OCR** | DeepSeek-OCR 3B | Latest (Oct 2025) | MIT |
| | Thunder Compute A100 | GPU rental | $0.66/hour |
| **Backend** | FastAPI | Latest | MIT |
| | Uvicorn | ASGI server | BSD |
| | Pydantic | Validation | MIT |
| **Frontend** | Next.js | 14+ | MIT |
| | React | 18+ | MIT |
| | TailwindCSS | Styling | MIT |
| **Database** | Supabase (Postgres 15+) | Free tier (MVP) | Open Source |
| | pgvector extension | Latest | PostgreSQL License |
| **ML Models** | BGE-base-en-v1.5 | 768-dim embeddings | MIT |
| | bge-reranker-base | Cross-encoder | MIT |
| | DeepSeek-V3 | Topic extraction (API) | Commercial API |
| **Libraries** | sentence-transformers | Embedding generation | Apache 2.0 |
| | transformers (HuggingFace) | Model loading | Apache 2.0 |
| | psycopg2 / asyncpg | Postgres client | BSD / Apache |
| **Storage** | Dropbox | PDFs + Markdown | Existing subscription |
| **Hosting** | DigitalOcean Droplet | 2GB RAM, 1 vCPU | $12/month (credit covered) |
| **Monitoring** | Python logging | Built-in | - |
| | Sentry (optional) | Error tracking | Free tier |
| **CI/CD** | GitHub Actions | Lint/test/deploy | Free for public repos |
| **Containerization** | Docker | Optional for deployment | Open Source |
| | Docker Compose | Local dev | Open Source |

---

## 15) Runbook (Developer)

### Environment Variables

```bash
# Database
DATABASE_URL=postgresql://user:pass@db.supabase.co:5432/postgres
SUPABASE_URL=https://xyz.supabase.co
SUPABASE_ANON_KEY=your_anon_key

# Storage
DROPBOX_ACCESS_TOKEN=your_dropbox_token
DROPBOX_PDF_FOLDER=/appeals-downloader/decisions

# ML Models
EMBEDDING_MODEL=BAAI/bge-base-en-v1.5
RERANKER_MODEL=BAAI/bge-reranker-base
DEEPSEEK_V3_API_KEY=your_deepseek_api_key

# Pipeline
PIPELINE_VERSION=2025.10-mvp1
OCR_BATCH_SIZE=5000

# API
API_KEY_ADMIN=your_admin_key
RATE_LIMIT_PER_HOUR=100
```

### Local Development Setup

**1. Database Setup (Supabase)**
```bash
# Create new Supabase project at https://supabase.com
# Enable pgvector extension in SQL Editor:
CREATE EXTENSION vector;

# Run schema migrations
psql $DATABASE_URL < schema/01_appeal_cases.sql
psql $DATABASE_URL < schema/02_documents.sql
psql $DATABASE_URL < schema/03_chunks.sql
psql $DATABASE_URL < schema/04_embeddings.sql
psql $DATABASE_URL < schema/05_topics.sql

# Import existing appeal_cases data
pg_dump --data-only --table=appeal_cases $OLD_SUPABASE_URL | psql $DATABASE_URL
```

**2. OCR Batch Processing (Thunder Compute)**
```bash
# SSH into Thunder Compute A100 instance
ssh user@thunder-compute-instance

# Clone DeepSeek-OCR repo
git clone https://github.com/deepseek-ai/DeepSeek-OCR
cd DeepSeek-OCR
pip install -r requirements.txt

# Mount Dropbox (or upload PDFs)
rclone mount dropbox:/appeals-downloader/decisions ~/pdfs --daemon

# Run OCR batch script
python scripts/batch_ocr.py \
  --input_dir ~/pdfs \
  --output_dir ~/markdown \
  --dropbox_upload \
  --batch_size 5000 \
  --compression x10
```

**3. Chunking & Indexing (Local or Droplet)**
```bash
# Install dependencies
pip install -r requirements.txt

# Run chunking pipeline
python scripts/chunk_documents.py \
  --markdown_dir ~/markdown \
  --database_url $DATABASE_URL \
  --pipeline_version 2025.10-mvp1

# Generate embeddings
python scripts/generate_embeddings.py \
  --model BAAI/bge-base-en-v1.5 \
  --database_url $DATABASE_URL \
  --batch_size 100

# Extract topics
python scripts/extract_topics.py \
  --api_key $DEEPSEEK_V3_API_KEY \
  --database_url $DATABASE_URL
```

**4. Start Backend (FastAPI)**
```bash
cd backend
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

**5. Start Frontend (Next.js)**
```bash
cd frontend
npm install
npm run dev  # Development server on http://localhost:3000
```

**6. Run Tests**
```bash
# Unit tests
pytest tests/unit/

# Integration tests
pytest tests/integration/

# Evaluation suite
python scripts/eval_suite.py --output results/eval_$(date +%Y%m%d).json
```

### Deployment (DigitalOcean Droplet)

**1. Provision Droplet**
- Size: Basic, 2GB RAM / 1 vCPU / 50GB SSD ($12/month)
- Image: Ubuntu 22.04 LTS
- Enable $150 credit

**2. Deploy Backend**
```bash
# SSH into Droplet
ssh root@your-droplet-ip

# Install dependencies
apt update && apt install -y python3.12 python3-pip nginx certbot

# Clone repo
git clone https://github.com/yourusername/appeals-search
cd appeals-search/backend

# Install Python packages
pip install -r requirements.txt

# Set up systemd service
cp deploy/appeals-backend.service /etc/systemd/system/
systemctl enable appeals-backend
systemctl start appeals-backend
```

**3. Deploy Frontend**
```bash
cd ../frontend
npm install
npm run build

# Serve with nginx
cp deploy/nginx.conf /etc/nginx/sites-available/appeals-search
ln -s /etc/nginx/sites-available/appeals-search /etc/nginx/sites-enabled/
systemctl restart nginx
```

**4. SSL Certificate (Let's Encrypt)**
```bash
certbot --nginx -d yourdomain.com
```

### Database Migrations

**Add new column:**
```sql
ALTER TABLE chunks ADD COLUMN new_field TEXT;
CREATE INDEX idx_chunks_new_field ON chunks(new_field);
```

**Re-index embeddings (new model):**
```bash
python scripts/generate_embeddings.py \
  --model new-embedding-model \
  --database_url $DATABASE_URL \
  --overwrite
```

### Backup & Restore

**Backup Supabase database:**
```bash
pg_dump $DATABASE_URL > backup_$(date +%Y%m%d).sql
```

**Backup Dropbox Markdown:**
```bash
rclone sync dropbox:/appeals-downloader/ ~/backups/dropbox/
```

**Restore:**
```bash
psql $NEW_DATABASE_URL < backup_20251022.sql
```

---

## 16) Definition of Done (MVP)

### Data & Processing
- [ ] All 72k PDFs processed with DeepSeek-OCR; Markdown stored in Dropbox
- [ ] OCR quality metrics captured: ≥95% of typed PDFs with score ≥0.85; ≥80% of scanned PDFs with score ≥0.75
- [ ] Tables preserved correctly in ≥80% of documents with tables
- [ ] All documents have PDF hash, Markdown hash, and pipeline version tracked
- [ ] 1-2M chunks created with anchors (case_number:page:para_index)

### Indexing & Search
- [ ] Embeddings generated for all chunks (BGE-base-en-v1.5 or E5-base-v2)
- [ ] HNSW index created on embeddings table
- [ ] Full-text search (tsvector) populated for all chunks
- [ ] Hybrid retrieval (lexical + vector with RRF fusion) functional
- [ ] bge-reranker-base integrated for top-100 → top-10 refinement
- [ ] Topic extraction completed for all chunks (DeepSeek-V3 API)

### API & Frontend
- [ ] FastAPI backend deployed with endpoints: `/search`, `/cases/{case_number}`, `/feedback`
- [ ] Rate limiting (100 requests/hour) and basic API key auth implemented
- [ ] Next.js frontend deployed with search interface, faceted filters, result cards
- [ ] "View PDF" links to Dropbox; "Report Issue" button functional
- [ ] OGL attribution displayed in footer and About page

### Evaluation & Quality
- [ ] 30-50 canonical queries created with planner input
- [ ] Ground truth curated (relevant case_numbers + anchors per query)
- [ ] Offline metrics meet targets: Recall@10 ≥0.8, nDCG@10 ≥0.75
- [ ] Reranker improves first-page precision by ≥10% over hybrid without reranking
- [ ] Evaluation results stored and reproducible

### Compliance & Transparency
- [ ] No privacy masking (PINS pre-redaction assumed); "Report Issue" button available
- [ ] AI-generated fields (topics) labeled with transparency indicator
- [ ] All results include source citations (case_number, anchor, PDF link)
- [ ] OGL attribution and data sources documented

### Testing & Security
- [ ] Unit tests passing (chunking, RRF fusion, quality validation)
- [ ] Integration tests passing (end-to-end retrieval)
- [ ] Load test: p95 latency <2s for 100 concurrent users
- [ ] HTTPS/SSL configured (Let's Encrypt)
- [ ] Secrets managed via environment variables (no hard-coded keys)

### Operations & Documentation
- [ ] Monitoring dashboard live (query volume, OCR quality, zero-result rate)
- [ ] Alerts configured (high latency, database errors, storage warnings)
- [ ] Developer runbook published (setup, deployment, troubleshooting)
- [ ] User guide published (how to search, interpret results, report issues)
- [ ] API documentation available (OpenAPI/Swagger)

### Cost
- [ ] Total MVP cost ≤$100: OCR $48-63 (one-time), hosting $0 (DigitalOcean credit)
- [ ] DigitalOcean credit utilized before expiration (6 weeks)
- [ ] Cost tracking and monitoring in place for post-MVP

### UAT & Release
- [ ] UAT completed with 3-5 planning professionals
- [ ] Positive feedback on usability, relevance, and citation accuracy
- [ ] MVP deployed to production (DigitalOcean Droplet)
- [ ] Stakeholders notified; initial user feedback collected

---

## 17) Post-MVP Enhancements

### Priority 1: Document Fetching Pipeline (Immediate Post-MVP)

**Problem:** MVP corpus covers appeals through June 30, 2025. Need incremental updates for decisions after that date.

**Solution:** Automated document fetching pipeline

**Components:**
1. **PINS API/Portal Monitoring**
   - Poll PINS casework database API weekly for new cases
   - Identify decisions dated after June 30, 2025
   - Resolve decision document URLs

2. **PDF Download Service**
   - Fetch new decision PDFs with retry/backoff logic
   - Compute SHA-256 hash; skip if already processed
   - Store in Dropbox with naming convention: `{case_number}_{decision_date}_{outcome}.pdf`
   - Update `appeal_cases` table with new metadata

3. **Incremental OCR Processing**
   - Trigger weekly/monthly OCR batch jobs on Thunder Compute A100
   - Process only new PDFs (not in `documents` table)
   - Cost: ~$1-2/month for 5,000 pages/month

4. **Automatic Re-indexing**
   - Chunk new Markdown documents
   - Generate embeddings and update vector index
   - Extract topics with DeepSeek-V3 API
   - No downtime for search service

**Timeline:** 2-3 weeks post-MVP
**Cost:** ~$1-2/month ongoing (OCR only; hosting already covered)

### Priority 2: LLM Answer Generation (RAG)

**Enhancement:** Add LLM-generated answer synthesis with inline citations

**Implementation:**
- User submits query; retrieve top-10 chunks (existing pipeline)
- Pass chunks + query to DeepSeek-V3 or GPT-4
- LLM generates 2-3 sentence answer with inline citations [case_number:page:para]
- Display answer above search results with "AI-generated" disclaimer
- Link citations to source paragraphs

**Benefits:**
- Faster insight for users (answer + original docs)
- Maintains transparency (citations + "view source")
- Aligns with PINS AI guidance (mark AI content, provide sources)

**Timeline:** 3-4 weeks post-MVP
**Cost:** ~$5-10/month (DeepSeek-V3 API at ~$0.001/request)

### Priority 3: Query Expansion

**Enhancement:** LLM rewrites user queries to improve recall

**Implementation:**
- User query: "materials in Westminster"
- LLM expands to: ["materials", "unsympathetic materials", "materials out of keeping", "design and materials", "brick", "render", "cladding"]
- Search using original query + expanded terms
- Merge results with RRF fusion

**Timeline:** 2 weeks post-MVP
**Cost:** Minimal (same DeepSeek-V3 API)

### Priority 4: Historical Backfill (10-Year Corpus)

**Enhancement:** Extend corpus to 10-year history (add 5 more years)

**Data Source:** PINS older dataset (cases 5-10 years old)
**Estimated:** ~50,000 additional decisions = 500,000 pages
**OCR Cost:** $40-60 one-time (Thunder Compute A100)
**Database:** Migrate to DigitalOcean Managed Postgres ($30/month for larger storage)

### Priority 5: Advanced Analytics

**Enhancements:**
- **Trends Dashboard**: Appeals allowed/dismissed over time by topic/LPA
- **Success Rate Analysis**: LPA comparison (% allowed by development type)
- **Topic Heatmap**: Popular topics by region/time period
- **Inspector Statistics**: Decision patterns by inspector

**Implementation:** Aggregation queries on existing data; visualization with D3.js or Chart.js

### Priority 6: Planning Data Integration

**Enhancement:** Link appeals to local plan policies and designations

**Data Sources:**
- Planning Data Platform APIs (designations, policy zones)
- Local plan documents (PDF parsing for policy text)

**Features:**
- Filter appeals by designation (Green Belt, AONB, Conservation Area)
- Link decision reasoning to specific local plan policies
- Cross-reference policy citations across appeals

### Priority 7: Multimodal Support

**Enhancement:** Process site plans, diagrams, and maps from PDFs

**Tools:**
- DeepSeek-OCR already supports image extraction
- Table Transformer for complex table layouts
- Vision-language models (GPT-4V) for diagram understanding

**Use Cases:**
- Extract site layout information
- Identify boundary disputes from diagrams
- OCR handwritten annotations on site plans

### Priority 8: Practitioner Workflows

**Enhancements:**
- **Saved Searches**: Users can save queries and get alerts for new matching decisions
- **Comparison Tool**: Side-by-side comparison of 2-3 similar appeals
- **Export Functionality**: PDF report generation with selected appeals
- **Annotations**: Users can add private notes to appeals

**Timeline:** 4-6 weeks post-MVP
**Requires:** User authentication, database schema extension

---

## 18) Deployment & Infrastructure

### Production Architecture (Post-MVP)

```
Load Balancer (DigitalOcean)
    ↓
App Server (DigitalOcean Droplet, 2GB RAM)
├── FastAPI backend (Uvicorn)
└── Next.js frontend (static build served by Nginx)
    ↓
Database (DigitalOcean Managed Postgres, 1GB)
├── appeal_cases (72k+ rows)
├── chunks (1-2M rows)
└── embeddings (1-2M rows with HNSW index)
    ↓
Storage
├── Dropbox (PDFs + Markdown)
└── DigitalOcean Spaces (optional migration)
    ↓
External Services
├── DeepSeek-V3 API (topic extraction, answer generation)
└── Thunder Compute A100 (batch OCR jobs)
```

### Scaling Considerations

**When to scale (metrics to watch):**
- Query latency p95 >2 seconds consistently
- Database CPU >80% sustained
- Storage >80% of Supabase free tier (400MB of 500MB)

**Scaling options:**
1. **Database**: Migrate to DigitalOcean Managed Postgres (1GB → 2GB tier)
2. **App Server**: Upgrade Droplet (2GB → 4GB RAM)
3. **Caching**: Add Redis for frequent queries (pgvector results cached)
4. **CDN**: Cloudflare for static assets

### CI/CD Pipeline

**GitHub Actions Workflow:**
```yaml
name: Deploy MVP

on:
  push:
    branches: [main]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - name: Run unit tests
        run: pytest tests/unit/
      - name: Run integration tests
        run: pytest tests/integration/

  deploy:
    needs: test
    runs-on: ubuntu-latest
    steps:
      - name: Deploy to DigitalOcean Droplet
        run: |
          ssh ${{ secrets.DROPLET_USER }}@${{ secrets.DROPLET_IP }} \
            'cd /app && git pull && systemctl restart appeals-backend'
```

---

## 19) Testing Strategy

### Unit Tests

**Coverage targets: ≥80% for core modules**

```python
# tests/unit/test_chunking.py
def test_markdown_chunking_preserves_headings():
    markdown = "# Main Issues\n\nParagraph 1\n\n## Decision\n\nParagraph 2"
    chunks = chunk_markdown_document(markdown, "3366844")
    assert len(chunks) == 2
    assert chunks[0]['section_heading'] == "Main Issues"
    assert chunks[1]['section_heading'] == "Decision"

# tests/unit/test_quality_validation.py
def test_ocr_quality_low_char_ratio():
    pdf_path = "test.pdf"  # 10 pages
    markdown = "A" * 500  # Only 500 chars for 10 pages (too low)
    metrics = validate_ocr_quality(pdf_path, markdown)
    assert metrics['char_ratio'] < 0.5
    assert metrics['score'] < 0.7

# tests/unit/test_hybrid_retrieval.py
def test_reciprocal_rank_fusion():
    lex_results = ["doc1", "doc2", "doc3"]
    vec_results = ["doc3", "doc1", "doc4"]
    merged = reciprocal_rank_fusion(lex_results, vec_results, alpha=0.6)
    assert merged[0][0] in ["doc1", "doc3"]  # Top results overlap
```

### Integration Tests

```python
# tests/integration/test_end_to_end.py
def test_search_returns_relevant_results():
    response = client.get("/search?q=materials+in+Westminster&k=10")
    assert response.status_code == 200
    results = response.json()['results']
    assert len(results) <= 10
    assert all('anchor' in r for r in results)
    assert all('ocr_quality' in r for r in results)

def test_case_retrieval():
    response = client.get("/cases/3366844")
    assert response.status_code == 200
    case = response.json()
    assert case['case_number'] == "3366844"
    assert 'lpa_name' in case
    assert 'chunks' in case
```

### Load Testing (Locust)

```python
# tests/load/locustfile.py
from locust import HttpUser, task, between

class SearchUser(HttpUser):
    wait_time = between(1, 3)

    @task(3)
    def search(self):
        self.client.get("/search?q=materials&lpa=Westminster")

    @task(1)
    def get_case(self):
        self.client.get("/cases/3366844")

# Run: locust -f tests/load/locustfile.py --users 100 --spawn-rate 10
```

### Test Data

**Fixture PDFs** (store in `tests/fixtures/`):
- `typed.pdf` - Recent typed decision (5 pages)
- `scanned.pdf` - Older scanned decision (10 pages)
- `with_tables.pdf` - Decision with conditions table (8 pages)
- `complex_layout.pdf` - Multi-column decision (12 pages)

**Fixture Markdown** (pre-generated from PDFs for fast tests)

**Fixture Database** (`tests/fixtures/test_db.sql`):
- 100 sample cases
- 500 sample chunks with embeddings
- All metadata fields populated

---

## 20) Conclusion

This MVP specification provides a complete, executable plan for building a semantic search system over 72,000 UK Planning Appeals decisions. Key strengths:

**Leverages Existing Assets:**
- 72k PDFs already downloaded (no fetching needed for MVP)
- Existing metadata table with 46 fields
- Dropbox storage already in use

**Cost-Effective:**
- Total MVP cost: $48-63 (OCR only; hosting covered by DigitalOcean $150 credit)
- Post-MVP: $28-61/month (well within acceptable range)
- Open-source tools throughout (DeepSeek-OCR, BGE embeddings, Supabase)

**Realistic Scope:**
- 8-week timeline achievable with Claude Code assistance
- Clear go/no-go decision points (Week 1-2 OCR validation)
- Defers complex features (RAG answers, query expansion) to post-MVP

**Quality-Driven:**
- OCR quality validation mandatory (≥95% typed, ≥80% scanned, tables critical)
- Evaluation metrics tracked (Recall@10 ≥0.8, nDCG@10 ≥0.75)
- Human feedback loop via "Report Issue" button

**Compliance-First:**
- Simplified privacy approach (PINS pre-redaction assumed)
- OGL attribution throughout
- AI transparency for generated fields (topics)
- Full citation trail (case_number:page:para anchors)

**Production-Ready:**
- Comprehensive schema with versioning and idempotency
- Deployment runbook with backup/restore procedures
- Testing strategy (unit, integration, load)
- Monitoring and alerting configured

The MVP delivers immediate value (searchable corpus of 72k decisions) while establishing a foundation for post-MVP enhancements (incremental updates, RAG answers, analytics, planning data integration).

---

## 21) Appendices

### A) Example Chunk Anchor Format
`{case_ref}:{page}:{paragraph}` e.g., `3340477:7:3`

### B) Pseudocode — Hybrid Retrieval with RRF Fusion

```python
def retrieve(query, filters, k=10, alpha=0.6):
    """
    Hybrid retrieval: lexical + vector with Reciprocal Rank Fusion

    Args:
        query: User query string
        filters: Dict with lpa, decision_date, decision, etc.
        k: Number of results to return
        alpha: Weight for vector results (0.6 = 60% semantic, 40% lexical)
    """
    # Lexical search (BM25-like via Postgres full-text)
    lex_results = search_fulltext(query, filters, k=200)

    # Vector search (ANN via pgvector with HNSW index)
    query_embedding = embed_query(query)  # BGE-base-en-v1.5
    vec_results = search_vector(query_embedding, filters, k=200)

    # Reciprocal Rank Fusion (combine lexical + vector)
    merged = reciprocal_rank_fusion(lex_results, vec_results, alpha=alpha, k=200)

    # Rerank top-100 with cross-encoder (bge-reranker-base)
    reranked = crossencoder_rerank(query, merged[:100])

    # Return top-10
    return topk(reranked, k=k)

def reciprocal_rank_fusion(lex_results, vec_results, alpha=0.6, k=200):
    """
    RRF fusion algorithm

    Score = alpha * (1 / (vec_rank + 60)) + (1-alpha) * (1 / (lex_rank + 60))
    """
    scores = defaultdict(float)

    for rank, chunk_id in enumerate(vec_results):
        scores[chunk_id] += alpha * (1.0 / (rank + 60))

    for rank, chunk_id in enumerate(lex_results):
        scores[chunk_id] += (1 - alpha) * (1.0 / (rank + 60))

    # Sort by score descending
    return sorted(scores.items(), key=lambda x: -x[1])[:k]
```

### C) OCR Batch Job Outline

```python
from pathlib import Path
from transformers import AutoModel, AutoTokenizer
import torch

# Load DeepSeek-OCR model (run on Thunder Compute A100)
model = AutoModel.from_pretrained(
    'deepseek-ai/DeepSeek-OCR',
    trust_remote_code=True,
    use_safetensors=True
).eval().cuda().to(torch.bfloat16)

tokenizer = AutoTokenizer.from_pretrained(
    'deepseek-ai/DeepSeek-OCR',
    trust_remote_code=True
)

# Process all PDFs in Dropbox folder
dropbox_folder = Path("~/dropbox/appeals-downloader/decisions")
markdown_output_folder = Path("~/dropbox/appeals-downloader/markdown")

for pdf_file in dropbox_folder.glob("*.pdf"):
    # Extract case_number from filename
    # Format: {case_number}_{decision_date}_{outcome}.pdf
    case_number = pdf_file.stem.split('_')[0]

    # Check if already processed (idempotency)
    pdf_hash = compute_sha256(pdf_file)
    if already_processed(case_number, pdf_hash):
        print(f"Skipping {case_number} (already processed)")
        continue

    # Run DeepSeek-OCR
    try:
        result = model.infer(
            tokenizer,
            prompt="<image>\n<|grounding|>Convert the document to markdown.",
            image_file=str(pdf_file),
            output_path=str(markdown_output_folder),
            base_size=1024,
            image_size=640,
            crop_mode=True,
            save_results=True,
            test_compress=True  # 7-10x compression
        )

        markdown_text = result['markdown']

        # Validate quality
        quality_metrics = validate_ocr_quality(pdf_file, markdown_text)

        # Save Markdown to Dropbox
        markdown_path = markdown_output_folder / f"{case_number}_{pdf_file.stem.split('_')[1]}_{pdf_file.stem.split('_')[2]}.md"
        markdown_path.write_text(markdown_text, encoding='utf-8')
        markdown_hash = compute_sha256(markdown_path)

        # Store metadata in database
        upsert_document_record(
            case_number=case_number,
            pdf_path=str(pdf_file),
            pdf_sha256=pdf_hash,
            markdown_path=str(markdown_path),
            markdown_sha256=markdown_hash,
            ocr_quality=quality_metrics['score'],
            ocr_engine='deepseek-ocr-3b',
            compression_mode='x10',
            pipeline_version='2025.10-mvp1',
            quality_metrics=quality_metrics  # char_ratio, has_tables, etc.
        )

        print(f"Processed {case_number}: quality={quality_metrics['score']:.2f}")

    except Exception as e:
        log_error(case_number, str(e))
        continue

print("Batch OCR complete!")
```

### D) Reciprocal Rank Fusion (RRF) Weights Tuning

During Week 5 evaluation, test different alpha values to find optimal balance:

```python
# Test different fusion weights
alpha_values = [0.4, 0.5, 0.6, 0.7, 0.8]

for alpha in alpha_values:
    results = []
    for query, ground_truth in eval_dataset:
        retrieved = retrieve(query, filters={}, k=10, alpha=alpha)
        recall = compute_recall(retrieved, ground_truth)
        ndcg = compute_ndcg(retrieved, ground_truth)
        results.append({'recall': recall, 'ndcg': ndcg})

    avg_recall = np.mean([r['recall'] for r in results])
    avg_ndcg = np.mean([r['ndcg'] for r in results])

    print(f"Alpha={alpha}: Recall@10={avg_recall:.3f}, nDCG@10={avg_ndcg:.3f}")

# Expected output:
# Alpha=0.4: Recall@10=0.76, nDCG@10=0.72  (too lexical-heavy)
# Alpha=0.5: Recall@10=0.79, nDCG@10=0.74  (balanced)
# Alpha=0.6: Recall@10=0.82, nDCG@10=0.76  (optimal - slightly semantic-heavy)
# Alpha=0.7: Recall@10=0.80, nDCG@10=0.75  (too semantic-heavy)
# Alpha=0.8: Recall@10=0.77, nDCG@10=0.73  (misses exact term matches)

# Choose alpha=0.6 (60% semantic, 40% lexical)
```

