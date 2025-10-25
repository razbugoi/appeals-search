Building a Semantic Search System for UK Planning Appeals (MVP for Appeals)

Introduction

England’s planning system is undergoing a digital overhaul.  The Extract initiative launched in June 2025 demonstrates government commitment to turning “mountains of old paper maps, PDFs and scanned documents into usable data” ￼.  Extract uses AI to transform geospatial information and handwritten planning documents into structured formats faster and more consistently than manual methods ￼.  Test trials have shown that Extract can digitise planning records in minutes instead of hours ￼ and will be rolled out to every English council by spring 2026 ￼.  This data-centric direction creates an opportunity for professional tools that can make appeal decisions and future planning applications searchable by meaning, not just by keywords.

Existing products like Claw AI and Appeal Finder provide keyword‑based searches across Planning Inspectorate (PINS) decisions, but none support true semantic questions.  To test whether a demand exists for such a tool, this document outlines how a modern semantic search system could be built for appeals (minimum viable product—MVP), drawing on government datasets, AI‑enabled document extraction and retrieval‑augmented generation (RAG) techniques.  It also highlights ethical and regulatory issues such a tool must address.

Data sources and licensing

Planning Inspectorate appeal datasets

PINS publishes a casework database that includes detailed information about appeal decisions for England over a five‑year rolling period ￼.  Field descriptions cover the reference number, local planning authority (LPA), decision dates, decision type (Allowed/Dismissed), procedure (written representations, hearing, inquiry), development type, reasons for appeal and other metadata ￼.  The dataset is available under the Open Government Licence and is updated regularly ￼.  An older dataset provides cases decided between five and ten years ago【232649318544610†L124-L130】, offering a historical baseline for training and evaluation.

Appeal decision documents

The casework spreadsheet is essential for metadata, but fully understanding an appeal requires the inspector’s decision letter.  Most decision letters are published as PDFs on the PINS portal.  They contain unstructured text describing the site, policies and reasons for the inspector’s decision.  To allow semantic search, these documents must be downloaded and processed.  Some older letters exist only as scanned PDFs, so optical character recognition (OCR) is needed.  The government’s Extract project illustrates how AI can convert scanned maps and text into structured datasets by combining large language models (LLMs) for textual extraction with computer‑vision models for image segmentation and georeferencing ￼.  This approach should be emulated for appeal documents.

Other contextual data

Appeal decisions refer to local plan policies, national planning policy framework (NPPF) paragraphs and site constraints (e.g., green belt, heritage assets).  A comprehensive system should link decisions to these data.  The Planning Data platform provides APIs and datasets on designations, policy zones, and planning applications ￼.  Linking appeals to these datasets would allow users to filter by policy context.

Document ingestion and processing

Building a semantic search tool starts with creating a high‑quality corpus of appeal decisions.
	1.	Document acquisition – Use the casework dataset to build a list of appeal references.  For each appeal, download the associated decision letter from the PINS portal or other sources.  If documents are provided only in printed form, follow Extract’s example and digitise them.  Government trials show that Extract can process a planning record in three minutes compared with 1–2 hours manually ￼, demonstrating that automated scanning and OCR are feasible at scale.
	2.	OCR and text extraction – Apply optical character recognition to scanned PDFs.  For typeset PDFs, extract text programmatically.  The Extract team built evaluation sets of planning documents and used LLMs to pull out key information such as dates, locations and decisions ￼.  Similar techniques can extract structured metadata (site address, LPA, decision outcome) and the free‑form inspector’s reasoning section.
	3.	Chunking and metadata tagging – Split each decision letter into manageable chunks (e.g., paragraphs or sections).  Tag each chunk with metadata such as case reference, date, LPA, development type, decision outcome and, critically, the key topics discussed (e.g., design, materials, heritage, highways).  To generate these topics, use LLM‑powered classification or zero‑shot topic modelling.  Knight Frank’s internal AI tool demonstrates that LLMs can summarise thousands of planning applications and produce a standardised dataset ￼, including categorising long prose into short reason descriptors ￼.  The same method can assign high‑level reasons for appeal decisions.
	4.	Evaluation dataset – Following the Extract team’s ‘evaluation‑driven development’ approach ￼, create a benchmark set of decision letters annotated by planning experts.  This dataset should include the correct extraction of key facts, topics and appeal outcomes.  Use it to evaluate OCR accuracy, metadata extraction and topic classification.
	5.	Privacy and compliance – The appeal dataset may contain personal names and addresses.  The system must respect the Open Government Licence and UK GDPR.  Only collect data necessary for the search task, and mask personal details in outputs by default.  PINS guidance on AI use requires practitioners to declare when AI has been used, identify which parts of documents are AI‑generated and ensure factual accuracy ￼.  The tool’s user interface should therefore display sources and note when AI summarisation is applied.

Semantic search architecture

Modern semantic search goes beyond keywords by representing text as high‑dimensional vectors that capture meaning.  Large language models can embed a query and documents into the same vector space, enabling similarity search even when words differ.  According to recent research, retrieval‑augmented generation couples a vector‑based retrieval layer with a generative LLM to improve factual grounding and domain specialisation ￼.  The typical pipeline consists of six components ￼:
	1.	Document loader – Ingest PDFs, HTML and other formats.
	2.	Chunker & OCR – Split documents and extract text ￼.
	3.	Embedding model – Convert text chunks into dense vector embeddings using models like sentence‑transformers or domain‑specific embedder ￼.
	4.	Vector store – Index vectors in a database (e.g., Weaviate, Pinecone, pgvector) optimised for nearest‑neighbour search ￼.
	5.	Retriever – Implement hybrid search combining dense vector similarity with keyword filters to improve precision for technical queries ￼.
	6.	LLM generator – Use an LLM to synthesise answers from retrieved chunks ￼.

A more refined semantic search architecture employs a multi‑stage process ￼:
	•	Query expansion – An LLM rewrites the user’s question into a set of related queries, broadening recall (e.g., expanding “materials dispute” to include synonyms and policy references) ￼.
	•	Initial retrieval – Use the query embedding to retrieve top‑k document chunks from the vector store.
	•	Re‑ranking with an LLM – A specialised LLM compares the full text of each candidate document to the query, scoring relevance and ordering results ￼.
	•	Direct answer generation – In a retrieval‑augmented generation (RAG) step, the LLM synthesises a concise answer grounded in the retrieved documents ￼.  This transforms the search engine into an answer engine.

Implementing semantic search for appeals therefore involves building a vector index of decision‑letter chunks and designing a retrieval pipeline that combines vector search with rule‑based filters (e.g., by LPA, date range or development type).  The system should return both the original decision excerpts and AI‑generated summaries.  The Pretius article notes that a combination of vector retrieval, LLM re‑ranking and RAG provides superior user experience and factual grounding ￼, while RAG reduces hallucination by anchoring answers in retrieved documents ￼.

Open‑source frameworks

Several open‑source frameworks accelerate development:
	•	LangChain – A modular orchestration library with building blocks for document loading, text splitting, embedding, retrieval and LLM calls.  Its flexibility makes it suitable for custom pipelines ￼.
	•	Haystack – An enterprise‑ready RAG framework with pipeline templates optimized for PDFs and hybrid retrieval, plus evaluation metrics ￼.
	•	LlamaIndex (formerly GPT Index) – Focused on indexing large document collections and connecting to vector databases.  It integrates with embedding models and LLMs to build RAG systems quickly.
	•	Morphik – Provides advanced multimodal RAG with page‑level image and text embeddings for diagrams and maps ￼.  While appeals are mostly text, Morphik’s approach may help handle site plans or images embedded in decisions.

Choosing a framework depends on desired flexibility and in‑house expertise.  LangChain or Haystack offer good starting points for a proof‑of‑concept, with the option to migrate to a lower‑code solution later.

Data ingestion layer
	1.	Scheduler & crawler – Monitor the PINS casework database and automatically download new appeals and decision letters.  For older appeals, backfill the dataset.
	2.	Pre‑processing service – Run OCR on scanned PDFs, extract text and parse metadata.  Use LLMs to summarise the reasons for refusal and classify topics (e.g., materials, design, heritage).  Store metadata in a relational database linked to the vector index.
	3.	Quality assurance – Compare extracted data against expert‑annotated evaluation sets ￼.  Alert human reviewers when extraction confidence is low.  Encourage human‑in‑the‑loop corrections to improve training data.

Vector index and retrieval layer
	1.	Embedding pipeline – Use a domain‑appropriate embedding model to convert each chunk into a vector.  Sentence‑transformer models offer a balance between accuracy and efficiency, while GPT‑based embeddings can capture nuance for legal language.  If cost is a concern, open‑source models can be fine‑tuned on planning text.
	2.	Vector database – Choose a vector store such as Weaviate, Pinecone or pgvector that supports similarity search and filters.  This will hold millions of vectors with metadata and allow filtering by LPA, date, decision type and topics.
	3.	Hybrid retrieval – Implement a retriever that combines dense vector similarity with keyword filters and BM25 ranking.  Hybrid retrieval improves precision for technical terms or reference numbers ￼.

Query handling and answer generation
	1.	Natural‑language interface – Expose a web interface where users (planning consultants, lawyers, local authority officers) can enter questions like “Find appeals in West Sussex dismissed in the last decade because of a disagreement about materials.”  Users should also be able to set filters (LPA, date range, appeal outcome).
	2.	Query expansion – Use an LLM to expand or reformulate the query to capture synonyms, relevant policy terms and case law ￼.  For example, “disagreement about materials” might expand to “unsympathetic materials,” “materials out of keeping” or specific policy references.
	3.	Initial retrieval – Generate an embedding for the query and fetch top‑k relevant document chunks from the vector store.  Apply filters (date, LPA, decision outcome) at this stage.
	4.	Re‑ranking – Use an LLM or smaller transformer model to re‑rank the candidates, comparing the query to the full text of each chunk for deeper relevance ￼.  Optionally incorporate term‑frequency features (BM25 scores) into the re‑ranker.
	5.	Answer generation – Apply a retrieval‑augmented generation step to synthesise an answer.  The system might produce a bullet‑point summary of why appeals were dismissed over materials in a given borough, linking each point to the relevant inspector’s decision.  Provide references (case IDs, paragraphs) to maintain transparency and allow users to read the primary documents.  RAG ensures that answers are grounded in retrieved documents and reduces hallucination ￼.

User interface and features
	•	Result presentation – Display a ranked list of appeals with key metadata (reference, site, date, outcome) and a snippet highlighting the relevant reasoning.  Provide links to full decision letters.
	•	Faceted filters – Allow users to refine results by LPA, appeal type, decision outcome, procedure type and development type, using the structured metadata from the casework dataset ￼.
	•	Interactive analytics – Offer simple charts showing trends (e.g., number of appeals dismissed for materials each year) and success rates by LPA.  Use aggregated metadata rather than LLM outputs for numeric accuracy.
	•	Transparency indicator – Mark where AI has summarised or classified information, in line with PINS guidance on AI use ￼.  Provide the ability to toggle between the original text and AI summary.

Ethical, legal and practical considerations

AI accuracy and bias

LLMs generate plausible text but do not truly understand context.  The Royal Town Planning Institute (RTPI) notes that LLMs operate by predicting likely word sequences and do not comprehend meaning ￼.  The Royal Society found that LLM‑generated summaries were almost five times more likely to contain broad generalisations, with newer models sometimes performing worse than earlier ones ￼.  A High Court judgement in June 2025 held that generative AI tools like ChatGPT are not capable of reliable legal research and may confidently assert falsehoods ￼.  Therefore, the system should avoid presenting AI‑generated content as authoritative; it must always link to the underlying decisions.  Human planners should review AI outputs, and the tool should offer users a way to report inaccuracies.

Environmental impact and sustainability

The Appeal Finder blog highlights that AI requires significant energy and water resources; one ChatGPT request may use ten times the electricity of a Google search ￼.  Designing a semantic search tool therefore has a sustainability dimension.  Developers should consider efficient models, use regionally appropriate data‑centre locations, and offer offline query modes (search by metadata only) to reduce LLM usage.

Transparency and human oversight

PINS guidance requires any AI‑generated content submitted in appeals to be clearly labelled and to identify the tools used ￼.  Users of the semantic search tool (planning consultants preparing appeals or local authority officers) should be reminded that the tool provides research support, not legal advice.  The final decisions and submissions must be drafted by professionals and based on full reading of the relevant documents.

Licensing and data protection

The PINS casework dataset and decision letters are published under the Open Government Licence ￼, but names and addresses may still be considered personal data.  Ensure the system complies with UK GDPR by masking personal information or obtaining consent where necessary.  Provide an opt‑out for individuals who do not want their names indexed.  Respect the copyright of any third‑party documents referenced in appeals.

Implementation roadmap (MVP)
	1.	Phase 1 – Prototype (2–3 months)
	•	Acquire the PINS casework database and a sample of decision letters (e.g., five years).  Ingest metadata into a relational database.
	•	Build a basic document processing pipeline: OCR, text extraction, chunking, and embedding generation.
	•	Index vectors in an open‑source vector database (e.g., pgvector).  Implement simple similarity search.
	•	Develop a minimal web interface with query input, filters (LPA, date range) and result list showing excerpts and metadata.
	•	Evaluate retrieval accuracy against expert‑annotated queries.  Iterate on text chunking and embeddings.
	2.	Phase 2 – Semantic search and RAG (3–6 months)
	•	Integrate query expansion using an LLM.  Add hybrid retrieval combining keyword filters with vector similarity ￼.
	•	Implement LLM re‑ranking and answer generation (RAG).  Provide direct answer summaries with citations to decision paragraphs.
	•	Create topic‑classification models for reasons of refusal using LLM zero‑shot labelling and manual review ￼.
	•	Add user‑interface features: interactive filtering, summary toggles, analytics dashboards.
	•	Conduct user testing with planning consultants and local authority officers.  Collect feedback on usability and relevance.
	3.	Phase 3 – Production and expansion (6–12 months)
	•	Extend the corpus to include older appeal decisions and relevant planning policies.  Link appeals to local plan datasets via the Planning Data API ￼.
	•	Harden the infrastructure: scale the vector database, implement caching, adopt DevOps practices.
	•	Build reporting tools (e.g., frequency of specific issues, inspector decision statistics).  Provide export functions.
	•	Prepare documentation addressing PINS AI usage requirements and data protection compliance.
	•	Explore monetisation models (subscription for professionals, freemium for public access).

Conclusion

Modernising England’s planning system depends not only on digitising documents but also on making decisions searchable and understandable.  Government projects like Extract have shown that AI can convert paper‑bound planning records into structured data quickly ￼ and that their rollout is imminent ￼.  By building a semantic search tool that combines AI‑enabled document extraction, vector embeddings, hybrid retrieval and retrieval‑augmented generation, planning professionals could query appeal decisions by meaning and context rather than by exact keywords.  Frameworks such as LangChain and Haystack provide the building blocks ￼, while the multi‑stage search process (query expansion, re‑ranking and answer generation) enhances recall and precision ￼.  However, caution is essential: RTPI and court guidance warns that LLMs may produce plausible but incorrect outputs ￼ ￼.  Any semantic search system must therefore maintain transparency, provide source links and rely on human expertise for final judgement.  With careful design, a semantic search MVP for appeals could demonstrate the value of AI while respecting the rigour and accountability that planning decisions require.