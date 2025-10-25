# Product Overview

## What We're Building

A semantic search system for UK Planning Inspectorate (PINS) appeal decisions that enables planning professionals to search 72,000+ appeal decision letters by meaning and context rather than exact keywords.

## Core Value Proposition

- **Semantic Search**: Find relevant appeals using natural language queries, not just keyword matching
- **Hybrid Retrieval**: Combines vector similarity search with traditional full-text search for optimal precision and recall
- **Full Citations**: Every result links back to the source PDF with paragraph-level anchors (case_number:page:para)
- **Rich Filtering**: Filter by LPA, date range, appeal type, decision outcome, procedure, and AI-classified topics
- **Quality Validation**: OCR quality scoring ensures reliable text extraction from both typed and scanned PDFs

## Target Users

Planning professionals including:
- Planning consultants preparing appeals
- Local authority officers researching precedents
- Planning inspectors reviewing similar cases
- Legal professionals working on planning matters

## Key Constraints

- **Budget**: MVP target <$100 total (OCR + hosting covered by DigitalOcean $150 credit)
- **Corpus**: 72,000 existing PDFs (2020-June 2025) already downloaded; no live fetching in MVP
- **Compliance**: UK GDPR compliant; Open Government Licence attribution; AI transparency labeling
- **Quality Thresholds**: ≥95% typed PDFs with OCR quality ≥0.85; ≥80% scanned PDFs with quality ≥0.75

## MVP Scope

**In Scope:**
- Full 72k document corpus processing with incremental validation gates
- Hybrid search (vector + lexical) with multi-query expansion and reranking
- Web UI with search, filters, results with citations
- Batch OCR processing (DeepSeek-OCR on Thunder Compute A100)
- Topic classification using controlled vocabulary
- User feedback collection ("Report Issue" button)

**Out of Scope (Post-MVP):**
- LLM answer generation (RAG synthesis)
- Live document fetching from PINS portal
- Knowledge graph construction
- Privacy masking UI (assumes PINS pre-redaction sufficient)
- Historical backfill beyond June 2025

## Success Metrics

- Recall@10 ≥ 0.80 on evaluation query set
- nDCG@10 ≥ 0.75 across benchmark queries
- p95 search latency < 2 seconds under 100 concurrent users
- OCR quality meets thresholds (95% typed, 80% scanned)
- Total MVP cost < $100
