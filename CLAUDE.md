# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a **Semantic Search System for UK Planning Appeals** - an MVP designed to make English Planning Inspectorate (PINS) appeal decisions searchable by meaning rather than keywords. The system uses AI-powered document extraction, vector embeddings, and retrieval-augmented generation (RAG) to enable natural language queries over planning appeal decisions.

## Architecture Overview

The system follows a 6-component RAG pipeline:

1. **Document Loader** - Ingest PDFs and HTML from PINS casework database
2. **Chunker & OCR** - Text extraction and document splitting using OCR for scanned PDFs
3. **Embedding Model** - Convert text chunks to vector embeddings (sentence-transformers or domain-specific models)
4. **Vector Store** - Index vectors for similarity search (Weaviate, Pinecone, or pgvector)
5. **Retriever** - Hybrid search combining vector similarity with keyword filters
6. **LLM Generator** - Answer synthesis from retrieved chunks with citations

### Multi-Stage Retrieval Process

The retrieval pipeline uses multiple stages for improved accuracy:
- **Query Expansion** - LLM rewrites user queries to include synonyms and policy references
- **Initial Retrieval** - Vector similarity search with metadata filters (LPA, date, decision type)
- **Re-ranking** - LLM scores candidates by relevance to the query
- **Answer Generation** - RAG step synthesizes answers grounded in retrieved documents

## Data Sources

- **PINS Casework Database** - 5-year rolling dataset under Open Government License
- **Appeal Decision Letters** - PDF documents (typed or scanned) from PINS portal

## Technology Stack

### Recommended RAG Frameworks
- **LangChain** - Modular orchestration for custom pipelines
- **Haystack** - Enterprise RAG with PDF pipelines and evaluation metrics
- **LlamaIndex** - Document indexing and vector database integration
- **Morphik** - Multimodal RAG for diagrams and site plans

### Vector Databases
- Weaviate
- Pinecone
- pgvector (PostgreSQL extension)

### Document Processing
- OCR for scanned PDFs (following Extract project approach)
- LLM-powered metadata extraction and topic classification
- Text chunking with metadata tagging (case reference, LPA, decision outcome, topics)

## Implementation Phases

### Phase 1 - Prototype (2-3 months)
- Data acquisition from PINS casework database
- Basic document processing: OCR, text extraction, chunking, embedding
- Simple vector database with similarity search
- Minimal web interface with filters and result display

### Phase 2 - Semantic Search & RAG (3-6 months)
- Query expansion using LLMs
- Hybrid retrieval (vector + keyword filters)
- LLM re-ranking and answer generation
- Topic classification for reasons of refusal
- User testing with planning professionals

### Phase 3 - Production & Expansion (6-12 months)
- Extend corpus with older decisions
- Link to local plan datasets via Planning Data API
- Infrastructure scaling and caching
- Reporting tools and analytics
- Documentation for PINS AI usage compliance

## Critical Compliance Requirements

### UK GDPR and Privacy
- Mask personal names and addresses in outputs by default
- Only collect data necessary for search tasks
- Provide opt-out for individuals who don't want names indexed
- Respect Open Government License terms

### PINS AI Usage Guidance
Per PINS requirements, all AI-generated content must:
- Declare when AI has been used
- Identify which parts are AI-generated
- Ensure factual accuracy with human oversight
- Display source links and case references

### Transparency Requirements
- Mark AI-summarized or classified information in the UI
- Provide toggle between original text and AI summary
- Include references (case IDs, paragraph numbers) for all generated answers
- Present as research support, not legal advice

## AI Accuracy Warnings

LLMs are probabilistic and can generate plausible but incorrect outputs. The system must:
- Always link to underlying decision documents
- Never present AI content as authoritative
- Enable human review and error reporting
- Use RAG to ground answers in retrieved documents and reduce hallucination
- Create evaluation datasets annotated by planning experts

Royal Town Planning Institute (RTPI) notes that LLMs predict word sequences without true comprehension. A June 2025 High Court judgment held that generative AI tools are not capable of reliable legal research.

## Sustainability Considerations

AI queries consume significant energy. Design should:
- Use efficient embedding models
- Consider regional data-center locations
- Offer metadata-only search mode to reduce LLM usage

## Key Features

### User Interface
- Natural language query input
- Faceted filters: LPA, appeal type, decision outcome, procedure type, development type
- Result presentation with metadata snippets and decision letter links
- Interactive analytics showing trends and success rates
- Transparency indicators for AI-generated content

### Data Processing
- Automated scheduler to monitor PINS database for new appeals
- Pre-processing service for OCR, metadata extraction, topic classification
- Quality assurance against expert-annotated evaluation sets
- Human-in-the-loop corrections

## Development Commands

*Note: This project is currently in the planning phase. Development commands will be added as implementation begins.*

## Repository Structure

*Note: Source code structure will be defined during Phase 1 implementation. The project currently contains only the specification document.*
