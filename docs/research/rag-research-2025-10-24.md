# RAG Research Findings — Reddit Review (24 Oct 2025)

This note reviews five recent Reddit threads related to production RAG and maps concrete, low‑risk improvements to the Appeals Semantic Search MVP. It also records follow‑ups for deeper exploration.

Sources reviewed:
- Production RAG: what we learned from processing 5M+ documents — https://www.reddit.com/r/Rag/comments/1oblymp/production_rag_what_we_learned_from_processing_5m/
- RAG Paper 10.22 (weekly paper roundup) — https://www.reddit.com/r/Rag/comments/1odt7gg/rag_paper_1022/
- Open‑source adaptive context system (Agentic Context Engineering) — https://www.reddit.com/r/Rag/comments/1ocgp7w/built_an_opensource_adaptive_context_system_where/
- From Search‑Based RAG to Knowledge‑Graph RAG — https://www.reddit.com/r/Rag/comments/1oc59qs/from_searchbased_rag_to_knowledge_graph_rag/
- Lightning‑fast vector search for legal docs — https://www.reddit.com/r/Rag/comments/1obes0m/how_i_built_lightningfast_vector_search_for_legal/

Local copies stored at docs/research/raw/ for reproducibility.

---

## Current MVP (quick context)
From the MVP overview, we already plan:
- Hybrid retrieval (pgvector + Postgres full‑text) with RRF fusion.
- Embeddings: BGE‑base‑en‑v1.5. Lightweight cross‑encoder reranker (bge‑reranker‑base).
- Markdown‑aware chunking with structure; snippet anchors back to original PDF.
- Evaluation: recall@10 and nDCG@10 on a curated query set; RRF alpha tuning.
- Cost/ops constraints: keep infra simple (Supabase + DO droplet), batch OCR.

The improvements below are designed to fit these constraints.

---

## Key Takeaways by Link

### 1) Production RAG at 5M+ docs (high ROI lessons)
- Multi‑query generation lifts recall materially. Expand the user query into several semantic and keyword variants (and/or conversation‑aware reformulations), retrieve for each in parallel, then re‑rank the union.
- Reranking is disproportionately impactful. A simple cross‑encoder reranker over 50 candidates pruned to ~15 consistently boosts precision and can mask suboptimal chunking.
- Chunking is make‑or‑break. Domain‑aware chunk boundaries and a small adjacency window often outperform naïve fixed‑size chunks.
- Frameworks are fine for prototyping, but production needs instrumentation and custom pieces (dedup, doc versioning, failure handling, eval harness).

Implications for us
- Add a query‑expansion stage (4–8 expansions/query) and re‑rank the merged set. Start with 50 candidates → top‑15 via cross‑encoder.
- Keep hybrid fusion (lexical + vector) but fuse after multi‑query union.
- Invest early in chunk quality and metadata (section type, paragraph id, headings) — already planned, but we should add neighbor‑window retrieval.

### 2) RAG Paper 10.22 (roundup)
- Active themes: multi‑hop/structured reasoning for retrieval, cost/uncertainty‑aware retrieval, compressed representations for speed, and legal‑domain QA workflows.

Implications for us
- Track multi‑hop query decomposition for questions involving policy chains (NPPF → local policy → application of tests). Add as a post‑MVP experiment.
- Consider uncertainty‑aware retrieval (score calibration + conservative answer modes) once we add answer synthesis.

### 3) Adaptive Context (Agentic Context Engineering)
- Agents execute → reflect → curate a “playbook” of retrieval strategies; semantic deduplication and delta updates keep the context small and relevant.

Implications for us
- Capture retrieval telemetry per query archetype (e.g., heritage/assets, amenity, highway safety). Learn which expansions, filters, and section weights work best; store as “retrieval profiles.”
- Use profiles to route future queries (MVP+: no agent loop in production yet, but the feedback data model can be implemented now).

### 4) Knowledge‑Graph RAG (anchored traversal)
- Graph‑first traversal shines when there’s a clear anchor (e.g., a PR diff). Bounded 1–2 hop traversal around anchors keeps complexity in check.

Implications for us
- Minimum viable KG for appeals: nodes = decisions, policies (NPPF paragraph, local plan policy), topics; edges = mentions/cites/discusses. Anchor traversal at the query’s recognised entities/policies. Post‑MVP pilot.

### 5) Lightning‑fast legal search
- Two‑tier search works well: case‑level for discovery/metadata, then section‑level for snippet extraction.
- FTS details matter (tokenisation, stemming, phrase/tsquery support, weighted tsvector, precomputed indexes) and should not be left to defaults.
- Overlap between lexical and vector improves when using good query expansion, tuned tokenisation, and fusion (RRF); “0% overlap” is a sign of misconfiguration.

Implications for us
- Add a case‑level index and view for discovery (filters + metadata) in addition to section‑level retrieval.
- Precompute and index weighted tsvector columns; add domain synonyms and phrase support; ensure no runtime to_tsvector.

---

## Recommended Improvements (prioritised)

### Must (fits MVP budget/complexity)
1) Multi‑query expansion
   - Generate 4–8 reformulations per query: mix of semantic paraphrases and keyword‑rich variants; include policy/code synonyms.
   - Retrieve for each, union results, then RRF‑fuse before reranking.
2) Stronger reranking configuration
   - Retrieve 50 candidates → cross‑encoder rerank → top‑15. Keep bge‑reranker‑base to start; consider m3 upgrades post‑eval.
3) Better FTS setup in Postgres
   - Precompute `tsv` columns with weighted fields (A: headings, B: section titles, C: body). Add phrase/tsquery paths and synonyms.
4) pgvector HNSW index + tuning
   - Use HNSW for approximate ANN. Tune `ef_search` at query time (e.g., 40–120) based on filters.
5) Chunk adjacency window
   - When scoring a hit, also consider ±1 neighboring chunk with a decay factor to capture cross‑paragraph reasoning.
6) Retrieval telemetry & eval harness
   - Log per‑stage candidates, scores, overlaps, and latency. Extend eval to compare: base vs +multi‑query vs +rerank.

### Should (MVP+ or quick add)
7) Two‑tier retrieval path
   - Case‑level discovery (metadata, parties, LPA, policies) → section‑level snippet extraction. Improves UX and supports metadata queries that chunks miss.
8) Section‑type weighting
   - Weight “Inspector’s reasoning” > “Site description” > “Conditions”. Already in spirit of MVP; make explicit in scoring.
9) Domain synonyms & expansions
   - Curate a small synonym map (e.g., “heritage asset” ↔ “listed building”, “conservation area”; “amenity” ↔ “living conditions”, “overbearing/overlooking”). Apply in the expansion stage.

### Later (post‑MVP experiments)
10) Light knowledge graph
    - Extract entities (policies, places, case refs) and mentions; build a small KG for anchored 1–2 hop traversal.
11) Adaptive retrieval profiles
    - Learn best retrieval settings per query archetype; route future queries accordingly.
12) Multi‑hop decomposition
    - For complex policy chains, decompose query and merge evidence, then (post‑MVP) generate answers.

---

## Implementation Sketches

### Multi‑query expansion (server)
- Generate expansions with a simple prompt template; cap at 6–8.
- Retrieve for each via hybrid search; union; RRF with alpha ~0.6; pass top‑50 to reranker.

Example expansion prompt
```
You are helping search UK planning appeal decisions.
Given the user question, produce 6 short search queries:
- 3 semantic paraphrases
- 3 keyword‑focused with policy/term variants
Include synonyms for planning terms (heritage, amenity, highways, green belt, overlooking/overbearing, materials), and policy references (NPPF, local plan policies). No quotes. One per line.
```

### Postgres FTS (weighted, synonyms, phrase)
- Precompute; avoid runtime `to_tsvector`.

Example
```sql
-- Weighted TSV (A > B > C)
ALTER TABLE chunks ADD COLUMN tsv tsvector;
UPDATE chunks SET tsv =
  setweight(to_tsvector('english', coalesce(heading,'')), 'A') ||
  setweight(to_tsvector('english', coalesce(section_title,'')), 'B') ||
  setweight(to_tsvector('english', coalesce(body_text,'')), 'C');
CREATE INDEX idx_chunks_tsv ON chunks USING GIN (tsv);

-- Phrase search example
-- WHERE tsv @@ phraseto_tsquery('english', 'character and appearance')
```

Synonyms
- Implement via a small expansion map at query time (safe for MVP) and test overlap gains before custom dictionaries.

### pgvector HNSW
```sql
-- cosine recommended for BGE
CREATE INDEX idx_chunks_vec_hnsw ON chunks USING hnsw (embedding vector_cosine_ops)
WITH (m=16, ef_construction=200);
-- Query-time tuning
-- SET ivfflat.probes or local GUCs if using IVFFlat; for HNSW control ef_search in query options
```

### Rerank configuration
- Candidate pool: 50 (post‑fusion union) → cross‑encoder → top‑15.
- Start with `bge-reranker-base`; compare later with m3 or Jina rerankers on our eval set (cost/latency permitting).

### Chunk adjacency window
- At scoring time, form a small 3‑chunk window [i‑1, i, i+1] with weights [0.2, 1.0, 0.2].
- Prevent duplicate windows using a stable window id.

### Two‑tier retrieval
- Case‑level table/view keyed by case_ref (metadata, parties, dates, outcome, policies mentioned).
- Section‑level chunks for snippet extraction. Wire UI to show both: top cases (left) and best passages (right) for selected case.

---

## Risks and Mitigations
- Cost/latency from multi‑query + rerank → cap expansions (≤8), cache expansion results per query hash, and test reuse across similar sessions.
- Over‑expansion reduces precision → use reranker and limit expansion length (<8 tokens for keyword variants).
- FTS tuning effort → start with weighted TSV + a dozen synonyms; iterate.

---

## Follow‑ups / Further Research
- Reranker choice: compare `bge-reranker-base` vs `bge-reranker-v2-m3` vs `jina-reranker-v2/v3` on our eval set (quality vs latency).
- HNSW tuning in pgvector: evaluate ef_search values (40, 80, 120) vs latency and recall under filters.
- Minimal appeals KG: feasibility study to auto‑extract policy mentions (NPPF paragraphs, local plan codes) and case‑to‑policy edges.
- Multi‑hop decomposition: test on queries needing policy tests (e.g., Paragraph 11 d) or Green Belt exceptions).
- Adaptive profiles: schema for storing per‑archetype retrieval telemetry and routing logic.

---

## Quick Checklist (MVP scope)
- [ ] Add expansion stage (4–8 variants) + union + fuse
- [ ] Increase candidate pool to 50; rerank → 15
- [ ] Precompute weighted TSV; add synonyms; add phrase path
- [ ] Create HNSW index for embeddings; tune ef_search
- [ ] Implement chunk adjacency window in scoring
- [ ] Extend eval to compare base vs +expansion vs +rerank
- [ ] Log retrieval telemetry (overlap, latency, top‑k diagnostics)


