# DeepSeek-OCR Analysis for UK Planning Appeals Semantic Search

**Document Date:** October 22, 2025
**Project:** Appeals Semantic Search MVP
**Analysis Focus:** DeepSeek-OCR integration with RAG frameworks and cloud hosting costs

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [DeepSeek-OCR Overview](#deepseek-ocr-overview)
3. [RAG Framework Integration](#rag-framework-integration)
4. [Cloud GPU Hosting Analysis](#cloud-gpu-hosting-analysis)
5. [Cost Projections](#cost-projections)
6. [Recommendations](#recommendations)
7. [References](#references)

---

## Executive Summary

**DeepSeek-OCR** is a highly promising solution for processing PINS appeal decision letters (PDFs) as part of the semantic search system. Released October 20, 2025, it offers:

- **97% accuracy** on complex legal/government documents
- **200,000+ pages/day** processing speed on single A100 GPU
- **Direct Markdown output** optimized for RAG pipelines
- **MIT license** (free for commercial use)
- **7-20x token compression** reducing downstream LLM costs
- **Exceptional value**: $40-100 one-time cost vs $750+ for commercial OCR APIs

**Key Finding:** DeepSeek-OCR addresses the critical OCR requirement for scanned PINS documents while being purpose-built for AI/RAG workflows.

---

## DeepSeek-OCR Overview

### What is DeepSeek-OCR?

DeepSeek-OCR is a 3-billion parameter Vision-Language Model (VLM) designed specifically for OCR and structured document conversion. It converts documents (PDFs, images) directly to Markdown format optimized for LLM ingestion.

### Key Capabilities

| Feature | Specification |
|---------|--------------|
| **Model Size** | 3B parameters (570M active per token - MoE architecture) |
| **File Size** | 6.67 GB (single safetensors shard) |
| **Output Format** | Markdown, HTML (preserves tables, layouts, structure) |
| **Document Types** | Typed PDFs, scanned PDFs (OCR), images, complex layouts |
| **Training Data** | 30M real PDF pages + synthetic charts, formulas, diagrams |
| **Accuracy** | 97% precision at 10x compression, 60%+ at 20x compression |
| **License** | MIT (open-source, commercial use allowed) |

### Strengths for Legal/Government Documents

- **Trained on legal filings** and enterprise PDFs
- **Preserves layout structure**: tables, headers, lists, citations
- **Key-value pair extraction** for forms and structured data
- **Near-lossless HTML/Markdown** reproduction for tables and charts
- **Dense document handling**: legal, financial, scientific PDFs
- **Multi-language support** with contextual correction

### Performance Benchmarks

- **A100 40GB GPU**: 200,000+ pages per day
- **Token efficiency**: 7-20x reduction vs traditional text extraction
- **Benchmark comparison**: Outperforms GOT-OCR2.0 (using 100 tokens vs 256) and MinerU 2.0 (using <800 tokens vs ~7,000)
- **Scalability**: 33 million pages/day on 20 servers (8x GPUs each)

### System Requirements

| Component | Requirement |
|-----------|-------------|
| **Python** | 3.12.9 |
| **CUDA** | 11.8+ |
| **PyTorch** | 2.6.0 |
| **Transformers** | 4.46.3 |
| **Flash-Attention** | 2.7.3 |
| **vLLM** | 0.8.5+cu118 |
| **VRAM** | 12-16 GB minimum (24 GB recommended) |
| **Precision** | bfloat16 (torch.bfloat16) |

### References

- **Hugging Face Model**: https://huggingface.co/deepseek-ai/DeepSeek-OCR
- **GitHub Repository**: https://github.com/deepseek-ai/DeepSeek-OCR
- **ArXiv Paper**: 2510.18234
- **Documentation**: https://docs.crawl4ai.com/advanced/pdf-parsing/ (comparative context)

---

## RAG Framework Integration

### Current Integration Status

**Important:** DeepSeek-OCR was released October 20, 2025 (just 2 days ago), so **no pre-built integrations** exist yet with LangChain, Haystack, or LlamaIndex.

**However**, integration is straightforward because:
1. DeepSeek-OCR outputs Markdown (the exact format RAG frameworks expect)
2. Uses standard HuggingFace Transformers library
3. Simple API: feed PDFs → get Markdown back

### Recommended Architecture Pattern

**Decoupled Design** (pre-processing + RAG):

```
PINS Decision Letters (PDFs)
    ↓
DeepSeek-OCR Batch Processing (separate service)
    ↓
Markdown + Metadata Storage (file system or DB)
    ↓
RAG Framework (LangChain/Haystack/LlamaIndex)
    ↓
Vector Database (pgvector/Weaviate/FAISS)
    ↓
Hybrid Retrieval + Answer Generation
```

**Benefits of decoupling:**
- OCR runs as batch jobs (weekly/monthly)
- RAG serves queries in real-time (always-on)
- Independent scaling of OCR and RAG components
- Can swap OCR solutions without breaking RAG pipeline

### Integration Example: DeepSeek-OCR Standalone

```python
from transformers import AutoModel, AutoTokenizer
import torch

# Load DeepSeek-OCR model
model = AutoModel.from_pretrained(
    'deepseek-ai/DeepSeek-OCR',
    trust_remote_code=True,
    use_safetensors=True
).eval().cuda().to(torch.bfloat16)

tokenizer = AutoTokenizer.from_pretrained(
    'deepseek-ai/DeepSeek-OCR',
    trust_remote_code=True
)

# Process PINS decision letter PDF
result = model.infer(
    tokenizer,
    prompt="<image>\n<|grounding|>Convert the document to markdown.",
    image_file='appeal_decision_12345.pdf',
    output_path='./processed',
    base_size=1024,        # Resolution for processing
    image_size=640,        # Image embedding size
    crop_mode=True,        # Handle multi-page documents
    save_results=True,     # Save Markdown to file
    test_compress=True     # Enable 7-20x compression
)

# Output: Clean Markdown ready for RAG
# result['markdown'] contains the converted text
```

### Integration with LangChain

```python
from langchain.text_splitter import MarkdownTextSplitter
from langchain.embeddings import HuggingFaceEmbeddings
from langchain.vectorstores import FAISS
from langchain_deepseek import ChatDeepSeek

# Step 1: Split Markdown from DeepSeek-OCR
text_splitter = MarkdownTextSplitter(
    chunk_size=1000,
    chunk_overlap=200
)
chunks = text_splitter.create_documents([result['markdown']])

# Step 2: Add metadata (case ref, LPA, date, decision, topics)
for chunk in chunks:
    chunk.metadata = {
        'case_ref': 'APP/12345',
        'lpa': 'Westminster',
        'decision': 'Dismissed',
        'date': '2024-03-15',
        'development_type': 'Householder',
        'topics': ['materials', 'design', 'conservation_area']
    }

# Step 3: Create embeddings
embeddings = HuggingFaceEmbeddings(
    model_name="sentence-transformers/all-MiniLM-L6-v2"
)

# Step 4: Store in vector database
vectorstore = FAISS.from_documents(chunks, embeddings)

# Step 5: Query with DeepSeek LLM
llm = ChatDeepSeek(model="deepseek-chat", temperature=0)

# Step 6: Build RAG chain
from langchain.chains import RetrievalQA

qa_chain = RetrievalQA.from_chain_type(
    llm=llm,
    chain_type="stuff",
    retriever=vectorstore.as_retriever(search_kwargs={"k": 5})
)

# Query example
response = qa_chain.run(
    "Find appeals in Westminster dismissed for materials in the last year"
)
```

**LangChain Resources:**
- DeepSeek Chat Integration: https://python.langchain.com/docs/integrations/chat/deepseek/
- LangChain Changelog: https://changelog.langchain.com/announcements/deepseek-integration-in-langchain

### Integration with Haystack

```python
from haystack import Pipeline, Document
from haystack.components.embedders import SentenceTransformersDocumentEmbedder
from haystack.components.writers import DocumentWriter
from haystack.document_stores import InMemoryDocumentStore

# Step 1: Convert DeepSeek-OCR output to Haystack Document
documents = [
    Document(
        content=result['markdown'],
        meta={
            'case_ref': 'APP/12345',
            'lpa': 'Westminster',
            'decision': 'Dismissed',
            'date': '2024-03-15',
            'topics': ['materials', 'design']
        }
    )
]

# Step 2: Build indexing pipeline
document_store = InMemoryDocumentStore()
embedder = SentenceTransformersDocumentEmbedder(
    model="sentence-transformers/all-MiniLM-L6-v2"
)
writer = DocumentWriter(document_store=document_store)

indexing_pipeline = Pipeline()
indexing_pipeline.add_component("embedder", embedder)
indexing_pipeline.add_component("writer", writer)
indexing_pipeline.connect("embedder", "writer")

# Step 3: Run indexing
indexing_pipeline.run({"embedder": {"documents": documents}})

# Step 4: Build retrieval pipeline
from haystack.components.retrievers import InMemoryEmbeddingRetriever
from haystack.components.builders import PromptBuilder
from haystack.components.generators import OpenAIGenerator

retrieval_pipeline = Pipeline()
retrieval_pipeline.add_component(
    "retriever",
    InMemoryEmbeddingRetriever(document_store=document_store)
)
# Add answer generation components...
```

**Haystack Resources:**
- GitHub: https://github.com/deepset-ai/haystack
- Documentation: Enterprise RAG framework with PDF pipeline templates

### Integration with LlamaIndex

```python
from llama_index import Document, VectorStoreIndex
from llama_index.llms.deepseek import DeepSeek

# Step 1: Convert DeepSeek-OCR output to LlamaIndex Document
documents = [
    Document(
        text=result['markdown'],
        metadata={
            'case_ref': 'APP/12345',
            'lpa': 'Westminster',
            'decision': 'Dismissed',
            'date': '2024-03-15'
        }
    )
]

# Step 2: Initialize DeepSeek LLM
llm = DeepSeek(
    model="deepseek-chat",
    api_key="your_api_key",
    temperature=0
)

# Step 3: Build vector index
index = VectorStoreIndex.from_documents(
    documents,
    llm=llm
)

# Step 4: Create query engine
query_engine = index.as_query_engine(
    llm=llm,
    similarity_top_k=5
)

# Step 5: Query
response = query_engine.query(
    "Find appeals dismissed for materials disagreements in Westminster"
)
print(response)
```

**LlamaIndex Resources:**
- DeepSeek Integration: https://docs.llamaindex.ai/en/stable/examples/llm/deepseek/
- RAG Tutorial with DeepSeek V3: https://zilliz.com/tutorials/rag/llamaindex-and-faiss-and-deepseek-v3-and-ollama-bge-m3

### Batch Processing Pipeline Example

```python
import os
from pathlib import Path

def process_pins_corpus(pdf_directory, output_directory):
    """
    Batch process PINS decision letters
    """
    pdf_files = list(Path(pdf_directory).glob("*.pdf"))

    for pdf_file in pdf_files:
        case_ref = pdf_file.stem  # Extract case reference from filename

        # Process with DeepSeek-OCR
        result = model.infer(
            tokenizer,
            prompt="<image>\n<|grounding|>Convert the document to markdown.",
            image_file=str(pdf_file),
            output_path=output_directory,
            base_size=1024,
            image_size=640,
            crop_mode=True,
            save_results=True
        )

        # Extract metadata using LLM (optional)
        metadata = extract_metadata_with_llm(result['markdown'])

        # Save to database or file system
        save_processed_document(case_ref, result['markdown'], metadata)

        print(f"Processed {case_ref}: {pdf_file.name}")

# Run batch processing
process_pins_corpus(
    pdf_directory="./pins_decisions/",
    output_directory="./processed_markdown/"
)
```

---

## Cloud GPU Hosting Analysis

### GPU Requirements for DeepSeek-OCR 3B

| Specification | Requirement |
|---------------|-------------|
| **Model Size** | 6.67 GB |
| **VRAM (Minimum)** | 12 GB |
| **VRAM (Recommended)** | 16-24 GB |
| **Precision** | bfloat16 |
| **Performance (A100 40GB)** | 200,000+ pages/day |

### Suitable GPU Options

| GPU Model | VRAM | Suitable? | Estimated Performance | Notes |
|-----------|------|-----------|----------------------|-------|
| **RTX 3090** | 24 GB | ✅ Excellent | 80-100K pages/day | Budget-friendly |
| **RTX 4090** | 24 GB | ✅ Excellent | 100-120K pages/day | Better efficiency |
| **A100 40GB** | 40 GB | ✅ Best | 200K+ pages/day | Proven benchmark |
| **A100 80GB** | 80 GB | ✅ Overkill | Same as 40GB | Unnecessary for 3B |
| **H100** | 80 GB | ✅ Overkill | Higher than A100 | Too expensive |

### Cloud Provider Pricing Comparison (October 2025)

#### Budget Options (Best Value)

| Provider | GPU | VRAM | Price/Hour | Monthly (730h) | Notes |
|----------|-----|------|------------|----------------|-------|
| **Thunder Compute** | A100 | 40GB | **$0.66** | **$482** | Cheapest A100 available |
| **Lambda Labs** | A100 | 40GB | $1.29 | $942 | Reliable, popular choice |
| **RunPod Community Cloud** | A100 | 80GB | $1.19 | $869 | Variable availability |
| **Vast.ai** | A100 | 40GB | ~$1.27 | ~$927 | Marketplace pricing varies |
| **RunPod Secure Cloud** | RTX 3090 | 24GB | ~$0.50 | ~$365 | Good for 3B model |

**Reliability Notes:**
- Thunder Compute: New provider, competitive pricing
- Lambda Labs: Industry standard, good reliability
- RunPod Community: Cheaper but occasional reliability issues
- Vast.ai: Decentralized marketplace, instances may disappear randomly

#### Premium Options (More Reliable)

| Provider | GPU | VRAM | Price/Hour | Monthly (730h) | Notes |
|----------|-----|------|------------|----------------|-------|
| **DigitalOcean** | H100 | 80GB | $2.99 | $2,183 | Overkill for 3B model |
| **DigitalOcean** | H100 | 80GB | $1.99* | $1,453* | *12-month commitment |
| **RunPod Secure** | A100 | 80GB | $1.64-1.74 | $1,197-1,270 | More stable infrastructure |
| **AWS/GCP/Azure** | A100 | 40GB | $3-5+ | $2,190-3,650+ | Enterprise tier pricing |

**DigitalOcean Details:**
- Per-second billing (pay only for usage time)
- Available data centers: NYC2, TOR1, ATL1, AMS3
- H100 configurations: 1X and 8X GPUs
- Official pricing page: https://www.digitalocean.com/pricing/gpu-droplets

### Provider Resources

| Provider | Pricing Page | Documentation |
|----------|-------------|---------------|
| **Thunder Compute** | https://www.thundercompute.com/blog/cheapest-cloud-gpu-providers-in-2025 | Cheapest GPU cloud comparison |
| **Lambda Labs** | https://lambdalabs.com/service/gpu-cloud | GPU cloud pricing |
| **RunPod** | https://www.runpod.io/pricing | Community vs Secure cloud |
| **Vast.ai** | https://vast.ai/ | Decentralized GPU marketplace |
| **DigitalOcean** | https://www.digitalocean.com/pricing/gpu-droplets | GPU Droplets (H100) |

### Cost Comparison: DeepSeek-OCR vs Commercial OCR APIs

| Solution | Pricing Model | Cost for 500K Pages | Cost for 5K Pages/Month |
|----------|---------------|---------------------|------------------------|
| **DeepSeek-OCR (Thunder Compute)** | $0.66/hour | **$40** (60 hours) | **$0.33/month** (0.5 hours) |
| **DeepSeek-OCR (Lambda Labs)** | $1.29/hour | **$77** (60 hours) | **$0.65/month** (0.5 hours) |
| **AWS Textract** | ~$1.50/1,000 pages | $750 | $7.50/month |
| **Google Document AI** | ~$1.50/1,000 pages | $750 | $7.50/month |
| **Azure Form Recognizer** | ~$1.50/1,000 pages | $750 | $7.50/month |

**Savings:** DeepSeek-OCR is **18x cheaper** than commercial OCR APIs for initial processing.

---

## Cost Projections

### PINS Dataset Assumptions

- **5-year PINS corpus**: ~50,000 appeal decisions
- **Average pages per decision**: 10 pages
- **Total initial corpus**: 500,000 pages
- **Ongoing new appeals**: ~5,000 pages/month

### Scenario 1: Thunder Compute A100 ($0.66/hour)

**Initial Processing:**
- Processing speed: 200,000 pages/day
- Time needed: 2.5 days (60 hours)
- **Cost: $40** (one-time)

**Ongoing Processing:**
- New pages: 5,000/month
- Time needed: 0.5 hours/month
- **Cost: $0.33/month** = **$4/year**

**Total First Year: $44**

### Scenario 2: Lambda Labs A100 ($1.29/hour)

**Initial Processing:**
- Time: 60 hours
- **Cost: $77** (one-time)

**Ongoing Processing:**
- Time: 0.5 hours/month
- **Cost: $0.65/month** = **$8/year**

**Total First Year: $85**

### Scenario 3: RunPod RTX 3090 ($0.50/hour)

**Initial Processing:**
- Processing speed: ~100,000 pages/day (estimated)
- Time needed: 5 days (120 hours)
- **Cost: $60** (one-time)

**Ongoing Processing:**
- Time needed: 1 hour/month
- **Cost: $0.50/month** = **$6/year**

**Total First Year: $66**

### Scenario 4: DigitalOcean H100 ($2.99/hour) - NOT RECOMMENDED

**Initial Processing:**
- Time: 60 hours
- **Cost: $179** (one-time)

**Ongoing Processing:**
- Time: 0.5 hours/month
- **Cost: $1.50/month** = **$18/year**

**Total First Year: $197**

**Verdict:** Overkill for 3B model, not cost-effective.

### Storage Costs

**Processed Markdown Storage:**
- 500,000 pages → ~5-10 GB Markdown text
- S3/DigitalOcean Spaces: ~$0.02/GB/month
- **Storage cost: $0.10-0.20/month** = **$1.20-2.40/year**

### Total MVP Cost Projection (Year 1)

| Component | Cost (Thunder Compute) | Cost (Lambda Labs) |
|-----------|----------------------|-------------------|
| Initial OCR processing | $40 | $77 |
| Ongoing OCR (12 months) | $4 | $8 |
| Markdown storage | $2 | $2 |
| **Total Year 1** | **$46** | **$87** |

**Years 2+:** ~$6-10/year (ongoing processing + storage only)

### Cost Optimization Strategies

1. **Batch Processing Schedule**
   - Don't run 24/7, process in batches
   - Initial: Single 2-3 day session for historical corpus
   - Ongoing: Weekly or monthly 30-60 minute sessions
   - Savings: 99%+ reduction vs always-on

2. **Spot/Preemptible Instances**
   - 50-70% discount on some providers
   - Acceptable for batch document processing
   - Risk: Interruption (can resume processing)

3. **Hybrid Approach**
   - Use budget provider for bulk processing
   - Keep premium provider as backup/fallback
   - Example: Thunder Compute primary, Lambda Labs backup

4. **Right-Size GPU**
   - RTX 3090 adequate for development/testing
   - A100 for production performance
   - Avoid H100 (unnecessary for 3B model)

5. **Storage Optimization**
   - Store processed Markdown locally or cheap cloud storage
   - S3/Spaces: ~$0.02/GB/month
   - Avoid storing raw PDFs in vector database

---

## Recommendations

### For MVP Development (Phase 1-2)

**Primary Recommendation: Thunder Compute A100**

- **Price:** $0.66/hour
- **Performance:** 200,000+ pages/day
- **Use Case:** Batch processing (weekly/monthly)
- **Initial Cost:** ~$40 for 5-year corpus
- **Ongoing Cost:** ~$1-5/month
- **Why:** Best value, proven A100 performance

**Alternative: RunPod RTX 3090**

- **Price:** $0.50/hour
- **Performance:** ~100,000 pages/day (estimated)
- **Use Case:** Budget-conscious development
- **Initial Cost:** ~$60
- **Ongoing Cost:** ~$0.50-2/month
- **Why:** Cheaper, adequate for testing
- **Caveat:** Community cloud reliability concerns

### For Production (Phase 3)

**Recommended: Lambda Labs A100**

- **Price:** $1.29/hour
- **Performance:** 200,000+ pages/day
- **Use Case:** Scheduled batch processing with reliability
- **Why:** Industry standard, better SLA and support
- **Cost:** ~$77 initial + $1-2/month ongoing

**Alternative: DigitalOcean GPU Droplets (H100)**

- **Price:** $1.99/hour (12-month commitment)
- **Use Case:** Only if 24/7 availability needed
- **Why:** Per-second billing, better support
- **Caveat:** Overkill for 3B model, consider only if scaling to larger models

### Integration Architecture

**Recommended Stack:**

```
Data Layer:
├── PINS Decision Letters (PDFs)
└── PostgreSQL + Metadata

OCR Layer (Batch Processing):
├── DeepSeek-OCR (3B)
├── Thunder Compute / Lambda Labs A100
└── Output: Markdown files + metadata

RAG Layer (Real-time):
├── LangChain or Haystack
├── Sentence-Transformers (embeddings)
├── PostgreSQL + pgvector (vector store)
└── DeepSeek-V3 or GPT-4 (answer generation)

Application Layer:
├── FastAPI backend
├── React/Next.js frontend
└── Faceted search + filters
```

### Implementation Roadmap

**Phase 1: Proof of Concept (Month 1-2)**

1. Set up Thunder Compute A100 instance
2. Install DeepSeek-OCR + dependencies
3. Process sample of 100-500 PINS decisions
4. Evaluate accuracy on legal documents
5. Measure processing speed and costs
6. Build basic LangChain integration

**Phase 2: MVP Development (Month 3-6)**

1. Process full 5-year PINS corpus (500K pages)
2. Build automated batch processing pipeline
3. Integrate with LangChain/Haystack
4. Set up pgvector database
5. Implement hybrid retrieval (vector + filters)
6. Build web interface with search

**Phase 3: Production (Month 6-12)**

1. Migrate to Lambda Labs for reliability
2. Set up scheduled batch processing (weekly)
3. Extend corpus to 10-year history
4. Add answer generation (RAG)
5. Implement user testing with planning professionals
6. Scale infrastructure as needed

### Risk Mitigation

| Risk | Mitigation |
|------|-----------|
| **DeepSeek-OCR too new** | Test thoroughly on sample PINS documents; have Tesseract OCR as backup |
| **GPU provider reliability** | Use hybrid approach (Thunder + Lambda); store processed Markdown separately |
| **Accuracy on scanned PDFs** | Create evaluation dataset with expert annotations; human review for low-confidence extractions |
| **Cost overruns** | Batch processing only; monitor usage; set budget alerts |
| **Integration complexity** | Decoupled architecture; start with simple pipeline; iterate |

### Next Steps

1. **Immediate Actions:**
   - Sign up for Thunder Compute account
   - Download sample PINS decisions (10-20 PDFs)
   - Test DeepSeek-OCR on sample documents
   - Measure accuracy and processing time

2. **Week 1-2:**
   - Set up development environment
   - Install DeepSeek-OCR dependencies
   - Process 100 PINS decisions
   - Create evaluation dataset

3. **Week 3-4:**
   - Build batch processing pipeline
   - Integrate with LangChain
   - Set up vector database
   - Test end-to-end workflow

4. **Month 2:**
   - Process full 5-year corpus
   - Evaluate cost vs commercial OCR
   - Build basic search interface
   - User testing with planning professionals

---

## References

### DeepSeek-OCR Resources

- **Official Hugging Face Model:** https://huggingface.co/deepseek-ai/DeepSeek-OCR
- **GitHub Repository:** https://github.com/deepseek-ai/DeepSeek-OCR
- **ArXiv Paper (2510.18234):** https://arxiv.org/abs/2510.18234
- **DeepSeek-OCR Technical Breakdown:** https://moazharu.medium.com/deepseek-ocr-a-deep-dive-into-architecture-and-context-optical-compression-dc65778d0f33
- **MarkTechPost Analysis:** https://www.marktechpost.com/2025/10/20/deepseek-just-released-a-3b-ocr-model-a-3b-vlm-designed-for-high-performance-ocr-and-structured-document-conversion/

### RAG Framework Resources

**LangChain:**
- DeepSeek Integration: https://python.langchain.com/docs/integrations/chat/deepseek/
- Changelog: https://changelog.langchain.com/announcements/deepseek-integration-in-langchain
- Documentation: https://python.langchain.com/

**Haystack:**
- GitHub: https://github.com/deepset-ai/haystack
- Documentation: https://docs.haystack.deepset.ai/

**LlamaIndex:**
- DeepSeek Integration: https://docs.llamaindex.ai/en/stable/examples/llm/deepseek/
- RAG Tutorial with DeepSeek V3: https://zilliz.com/tutorials/rag/llamaindex-and-faiss-and-deepseek-v3-and-ollama-bge-m3
- Documentation: https://docs.llamaindex.ai/

### Cloud GPU Provider Resources

**Pricing Comparisons:**
- Thunder Compute (Cheapest GPU Clouds): https://www.thundercompute.com/blog/cheapest-cloud-gpu-providers-in-2025
- GPU Price Comparison 2025: https://getdeploying.com/reference/cloud-gpu
- Paperspace Alternatives: https://www.thundercompute.com/blog/paperspace-alternative-budget-cloud-gpus-for-ai-in-2025

**Provider Pages:**
- Thunder Compute: https://www.thundercompute.com/
- Lambda Labs GPU Cloud: https://lambdalabs.com/service/gpu-cloud
- RunPod Pricing: https://www.runpod.io/pricing
- RunPod GPU Comparison: https://www.runpod.io/articles/comparison/a100-cloud-comparison
- Vast.ai: https://vast.ai/
- DigitalOcean GPU Droplets: https://www.digitalocean.com/pricing/gpu-droplets
- DigitalOcean Documentation: https://docs.digitalocean.com/products/droplets/details/pricing/

### Performance Benchmarks

- DeepSeek-OCR Performance Analysis: https://www.analyticsvidhya.com/blog/2025/10/deepseeks-ocr/
- Token Compression Study: https://www.indexbox.io/blog/deepseek-releases-multimodal-model-for-text-compression/
- WinBuzzer Analysis: https://winbuzzer.com/2025/10/21/deepseeks-new-ocr-ai-compresses-documents-by-10x-shifting-strategy-after-chip-war-setbacks-xcxwbn/

### Additional Context

**Crawl4AI Comparison:**
- Crawl4AI Documentation: https://docs.crawl4ai.com/
- PDF Parsing Capabilities: https://docs.crawl4ai.com/advanced/pdf-parsing/
- GitHub Repository: https://github.com/unclecode/crawl4ai
- MCP RAG Server: https://github.com/coleam00/mcp-crawl4ai-rag

**Note:** Crawl4AI is excellent for web scraping but lacks OCR for scanned PDFs (requires external OCR), making DeepSeek-OCR the better choice for PINS appeal documents.

---

## Appendix: Comparison with Other OCR Solutions

| Solution | Scanned PDF OCR | Markdown Output | Legal Docs | Cost (500K pages) | License |
|----------|----------------|-----------------|------------|-------------------|---------|
| **DeepSeek-OCR** | ✅ Yes | ✅ Native | ✅ Trained on legal | $40-100 | MIT (Open) |
| **Crawl4AI** | ❌ No (external OCR needed) | ✅ Native | ⚠️ Not specialized | Self-hosted | Open Source |
| **Tesseract OCR** | ✅ Yes | ❌ Plain text only | ❌ No specialization | Free | Apache 2.0 |
| **AWS Textract** | ✅ Yes | ❌ JSON output | ✅ Good accuracy | $750 | Commercial |
| **Google Document AI** | ✅ Yes | ❌ JSON output | ✅ Good accuracy | $750 | Commercial |
| **Azure Form Recognizer** | ✅ Yes | ❌ JSON output | ✅ Good accuracy | $750 | Commercial |
| **GOT-OCR2.0** | ✅ Yes | ⚠️ Requires conversion | ⚠️ General | Self-hosted | Open Source |
| **MinerU** | ✅ Yes | ⚠️ Requires conversion | ⚠️ General | Self-hosted | Open Source |

**Verdict:** DeepSeek-OCR offers the best combination of accuracy, cost, and RAG-readiness for the PINS appeals use case.

---

**Document Version:** 1.0
**Last Updated:** October 22, 2025
**Author:** Analysis for Appeals Semantic Search MVP
