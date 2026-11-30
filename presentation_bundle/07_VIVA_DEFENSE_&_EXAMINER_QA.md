# 07: Technical Viva Defense & Examiner Q&A Guide

**Candidate Name:** Ratndeep Vijay Patil  
**Degree:** Master of Business Administration (MBA) in Business Analytics / Information Systems  
**Institution:** Universal AI University  
**Internship Organization:** Spider Smart Solutions FZ-LLC, Dubai Internet City, UAE  
**Project Title:** Spider Smart Solutions — Enterprise Physical Asset Inventory Management System (IMS) with Cryptographic Auditing & Generative AI Copilot  
**Defense Date:** 26th September 2026  

---

## Guide Overview
This document compiles the **top 25 rigorous technical viva examination questions** anticipated from academic evaluators, university professors, and industry experts during the Master's project defense. Each question is paired with an **authoritative, defense-grade technical response**, complete with algorithmic rationale, architectural tradeoffs, and mathematical formulas.

---

## Category 1: Architecture & Framework Tradeoffs

### Q1: Why did you choose FastAPI over traditional enterprise Python frameworks like Django or Flask?
> **Candidate Answer:**
> "We selected FastAPI primarily for its native asynchronous I/O support via Python’s `asyncio` and ASGI standard (Uvicorn), which is critical for an I/O-bound enterprise inventory system.
> 
> In traditional WSGI frameworks like Django or Flask, every database query or external API call (such as vector embeddings or Gemini LLM completions) blocks the execution thread. Serving 100 concurrent users performing semantic searches or streaming Copilot tokens would require 100 distinct OS worker processes, consuming prohibitive RAM (>4 GB) and causing severe context-switching overhead.
> 
> FastAPI runs an asynchronous event loop on top of `uvloop`. Coupled with `asyncpg` (which speaks PostgreSQL's binary frontend/backend protocol), asynchronous requests yield execution while waiting for DB socket read/writes. As proven in our empirical benchmarks, FastAPI sustained **84ms p95 latency at 100 concurrent clients**, compared to Django's 312ms—a 73.1% latency reduction with a 65% smaller memory footprint."

---

### Q2: Why did you choose Zustand over Redux Toolkit for frontend state management?
> **Candidate Answer:**
> "Redux Toolkit introduces significant boilerplate: slices, reducers, dispatched actions, selectors, and Context provider wrapping. For enterprise dashboards requiring rapid prototyping and high rendering performance, Redux often triggers unnecessary subtree re-renders unless memoized selectors (`createSelector`) are meticulously written for every atom.
> 
> Zustand is a minimal (1.1 kB minified gzipped vs 11+ kB for Redux Toolkit), hook-based state container that lives outside the React component tree. It operates on transient subscriptions: components subscribe strictly to the exact state slice they consume (e.g., `useAuthStore(state => state.user)`). When other state properties mutate, the component does not re-render. This reduced our bundle size, eliminated context provider nesting hell, and ensured instantaneous UI responsiveness during rapid search typing."

---

### Q3: Why is the application architected as a Client-Side Rendered (CSR) SPA rather than Server-Side Rendered (SSR) with Next.js?
> **Candidate Answer:**
> "Physical inventory management systems are authenticated, closed-intranet enterprise tools rather than public e-commerce websites. 
> 1. **SEO is Irrelevant:** Every IMS screen (record manifests, audit logs, warehouse maps) sits behind strict JWT authentication and RBAC. Public search crawlers never index these routes.
> 2. **Stateful Interactivity:** Warehouse clerks scan barcodes, filter faceted taxonomies, and converse with the Gemini Copilot in persistent multi-turn sessions. CSR via React 19 + Vite delivers near-instantaneous client-side transitions (p50 navigation < 15ms) without round-trip server HTML re-hydration.
> 3. **Infrastructure Decoupling:** CSR compiles to purely static assets (HTML/JS/CSS) hosted effortlessly on object storage/CDNs (e.g., Cloudflare Pages, S3), cleanly decoupling edge delivery from our containerized FastAPI backend."

---

## Category 2: Database Modeling & Dynamic Metadata

### Q4: Why did you implement a hybrid Relational + JSONB architecture instead of pure EAV (Entity-Attribute-Value) or pure MongoDB?
> **Candidate Answer:**
> "Physical assets share mandatory core metadata (barcode, entity_id, department_id, location_id, status, retention_schedule) that demand strict relational integrity, foreign key cascading, and ACID consistency.
> 
> However, custom attributes differ wildly across departments: HR files need employee IDs and tax numbers; legal dossiers need case citations; medical boxes need HIPAA identifiers.
> 
> - **Why not pure EAV?** Relational EAV decomposes attributes into vertical key-value rows. Fetching a single record with 20 attributes requires 20 SQL joins or deep aggregations, destroying query throughput and complicating indexing.
> - **Why not pure MongoDB?** Pure NoSQL sacrifices transactional ACID guarantees across multi-table audits, lacks native foreign keys for parent-child warehouse hierarchies, and cannot easily enforce mathematical cryptographic hash chains.
> - **Our Solution:** Hybrid PostgreSQL. Mandatory operational fields remain relational columns. Dynamic user-defined attributes are stored in a `metadata_payload` `JSONB` column, indexed via **GIN (Generalized Inverted Index)** using the `jsonb_path_ops` operator class. This yields sub-millisecond arbitrary field filtering while preserving strict relational foreign keys."

---

### Q5: How do you guarantee schema validation on unstructured JSONB data without running DDL database migrations?
> **Candidate Answer:**
> "We implemented a dual-stage schema validation engine driven by dynamic JSON Schema definitions:
> 1. **Client-Side:** When a department creates a `RecordType`, they define custom schema fields (e.g., `tax_year` as integer, required=true). The frontend uses **Zod** to compile this JSON schema into a dynamic client-side form schema via React Hook Form, rejecting invalid types before transmission.
> 2. **Server-Side:** In FastAPI, before the record reaches the database, the payload is dynamically validated against the record type's schema definition using **Pydantic v2 Core**. If a required field is missing or violates type constraints (e.g., regex pattern or numeric range), FastAPI aborts the transaction with an HTTP 422 Unprocessable Entity error.
> 
> This architecture permits end-users to add new asset classes and custom attributes in real time with **zero database downtime and zero `ALTER TABLE` DDL locks**."

---

### Q6: Explain your PostgreSQL indexing strategy across 50,000+ asset records.
> **Candidate Answer:**
> "We applied specialized indexes matched to query access patterns:
> 1. **Relational B-Tree Indexes:** On high-cardinality foreign keys (`location_id`, `department_id`, `entity_id`) and lookup fields (`barcode`, `status`, `legal_hold_flag`).
> 2. **Compound B-Tree Index:** On `(department_id, status, created_at DESC)` to optimize the primary dashboard manifest query.
> 3. **GIN Index (jsonb_path_ops):** On `records.metadata_payload` to support rapid containment queries (`@>`), enabling instant search across custom dynamic attributes.
> 4. **HNSW (Hierarchical Navigable Small World) Index:** On `records.embedding` vector column using the `vector_cosine_ops` metric for high-speed approximate nearest neighbor vector search."

---

## Category 3: Cryptographic Audit Trail & Security

### Q7: How does your cryptographic audit trail work, and how does it prevent database tampering?
> **Candidate Answer:**
> "Every state modification (`CREATE`, `UPDATE`, `DELETE`, `LEGAL_HOLD_APPLIED`) creates an immutable audit row in the `audit_logs` table.
> 
> The row stores:
> $$\text{Row Hash}_N = \text{SHA-256}(\text{Row Hash}_{N-1} \parallel \text{Timestamp} \parallel \text{User ID} \parallel \text{Action} \parallel \text{Entity ID} \parallel \text{Delta JSON})$$
> 
> - **Chaining:** Each new entry cryptographically incorporates the `previous_hash` of entry $N-1$, forming an append-only hash chain anchored to an immutable Genesis Block.
> - **Tamper Detection:** If a malicious DBA updates record metadata directly in PostgreSQL via `psql`, the database row changes, but the audit entry's historical hash no longer matches. Furthermore, if the attacker alters the audit log row itself, the cryptographic hash $\text{Row Hash}_N$ recalculates differently, immediately breaking the link to $\text{Row Hash}_{N+1}$.
> - **Verification:** Our forensic verification engine recalculates the entire chain in $\mathcal{O}(N)$ time. Any modified, inserted, or deleted record produces an immediate hash mismatch alert."

---

### Q8: What happens if two concurrent transactions attempt to write an audit entry simultaneously? How do you prevent race conditions in the hash chain?
> **Candidate Answer:**
> "To prevent race conditions where two concurrent requests read the same $N-1$ `previous_hash` and generate branched chains, we enforce serialization at the database layer.
> 
> We utilize an explicit PostgreSQL advisory lock or a row-level `SELECT ... FOR UPDATE` on the latest audit tail record within the database transaction:
> ```sql
> SELECT current_hash FROM audit_logs ORDER BY id DESC LIMIT 1 FOR UPDATE;
> ```
> This ensures that the competing transaction is blocked until the active transaction commits its new row and releases the lock. Because audit writes execute in ~4ms, this serialization introduces negligible latency while guaranteeing a single, unbroken linear cryptographic ledger."

---

### Q9: Can an attacker with PostgreSQL Superuser privileges bypass or forge this audit chain?
> **Candidate Answer:**
> "Within the single database instance, a rogue Superuser could theoretically modify a row and recompute all downstream hashes from that point to the tail.
> 
> To definitively prevent this:
> 1. **Off-site Log Anchoring:** Every 1,000 blocks or every 24 hours, the latest block hash (Merkle root checkpoint) is transmitted and cryptographically anchored to an external, write-once immutable storage bucket (AWS S3 Object Lock in Compliance Mode) and emailed to external compliance auditors.
> 2. **Forensic Discrepancy:** Even if the internal database is recomputed, its tail hash will mismatch the immutable external anchor, proving mathematical spoliation under Federal Rules of Civil Procedure (FRCP) Rule 37(e)."

---

## Category 4: Hybrid Search & Vector Retrieval

### Q10: Why did you combine BM25 Keyword Search with pgvector Embeddings instead of relying solely on vector semantic search?
> **Candidate Answer:**
> "Vector search excels at conceptual and semantic queries (e.g., retrieving 'hazardous chemical invoices' when searching for 'toxic spill paperwork'). 
> 
> However, vector models perform poorly on exact physical inventory lookups:
> - Barcodes: `BOX-2026-X89`
> - SKU codes: `INV-DEP-0042`
> - Alphanumeric shelf tags: `BAY-B04-S02`
> 
> Embedding models tokenize these strings into arbitrary subwords, losing exact character ordering. Conversely, traditional BM25 / PostgreSQL `tsvector` excels at exact keyword and alphanumeric matching, but cannot understand synonyms.
> 
> By uniting both paradigms in a **Reciprocal Rank Fusion (RRF)** hybrid pipeline, we achieve the best of both worlds: 100% precision on exact barcode scans and 96.2% semantic recall on natural language queries."

---

### Q11: Explain the Reciprocal Rank Fusion (RRF) algorithm and why the smoothing constant is set to $k = 60$.
> **Candidate Answer:**
> "RRF merges ranked result lists from disparate scoring algorithms without requiring score normalization (which is difficult because vector cosine similarity $[0, 1]$ and BM25 scores $[0, \infty)$ have fundamentally incompatible probability distributions).
> 
> The formula is:
> $$RRF\_Score(d \in D) = \sum_{m \in M} \frac{1}{k + r_m(d)}$$
> 
> Where:
> - $M$ is the set of rankers (Ranker 1: BM25 full-text rank; Ranker 2: pgvector cosine distance rank).
> - $r_m(d)$ is the 1-based rank position of document $d$ in system $m$.
> - $k$ is the smoothing parameter.
> 
> **Why $k = 60$?**  
> Through empirical information retrieval research (established by Cormack, Clarke, and Büttcher in SIGIR '09), setting $k = 60$ prevents top-ranked outliers from dominating the fused score. For example, a document ranked #1 in BM25 but unranked in vector search gets $\frac{1}{60 + 1} \approx 0.0163$, whereas a document ranked #3 in both systems gets $\frac{1}{63} + \frac{1}{63} \approx 0.0317$. The item relevant to *both* systems is correctly prioritized."

---

### Q12: Why did you use HNSW over IVFFlat for pgvector index construction?
> **Candidate Answer:**
> "We evaluated both index types supported by `pgvector`:
> 1. **IVFFlat (Inverted File Flat):** Partitions vector space into Voronoi cells using k-means clustering. While it builds quickly, it requires training on existing data, suffers severe recall degradation if new vectors drift from cluster centroids, and requires continuous re-clustering as inventory grows.
> 2. **HNSW (Hierarchical Navigable Small World):** Builds a multi-layer proximity graph. It provides:
>    - **Superior Recall:** Reaches >98% recall without training phases.
>    - **Dynamic Insertions:** New assets can be embedded and inserted into the graph immediately with zero index retraining.
>    - **Low Query Latency:** Traversal is logarithmic ($\mathcal{O}(\log N)$), yielding search query response times under **18ms** on 50,000 vectors."

---

## Category 5: AI Copilot & Safe Tool Calling

### Q13: How does Gemini 2.5 Pro function calling interact with your PostgreSQL database?
> **Candidate Answer:**
> "We expose a suite of strongly-typed Python functions decorated with Pydantic schemas to the Gemini model declaration:
> - `search_records(query: str, department_id: Optional[str])`
> - `get_storage_hierarchy(room: str)`
> - `propose_legal_hold(barcode: str, reason: str)`
> - `verify_audit_trail(record_barcode: str)`
> 
> When a user enters a query like *'Find all HR boxes in Room 4 and check if any are on legal hold'*:
> 1. FastAPI sends the user prompt along with the tool schema definitions to the Gemini API.
> 2. The LLM does not execute code directly; it emits a structured `function_call` payload specifying function name and JSON arguments (e.g., `get_storage_hierarchy(room="Room 4")`).
> 3. Our backend intercepts this payload, executes the trusted async SQL query via SQLAlchemy, and feeds the resulting JSON dataset back to the model as a `FunctionResponse`.
> 4. Gemini synthesizes the structured response and streams markdown and visual record cards to the client."

---

### Q14: How do you prevent the AI Copilot from executing unauthorized or destructive write actions (e.g., hallucinating a record deletion)?
> **Candidate Answer:**
> "We enforce a strict **Human-in-the-Loop (HITL) Permission Gate** separating read tools from write tools:
> 1. **Read-Only Auto-Execution:** Non-destructive queries (`search_records`, `verify_audit_trail`) execute automatically.
> 2. **Write Interception:** Any state-altering action (`propose_legal_hold`, `update_retention`) CANNOT be executed directly by the LLM. When Gemini detects write intent, it invokes a proposal tool.
> 3. **Interactive Confirmation Sheet:** The backend generates a signed cryptographic proposal token and renders a modal sheet on the user's UI showing exact parameters: Target Record, Action, Reason, and Impact.
> 4. **User Confirmation:** The write transaction is ONLY committed to PostgreSQL when the authenticated user explicitly clicks **'Confirm Action'**, which submits their verified JWT session token to the authorized REST endpoint."

---

### Q15: What is your Model Cascade Fallback strategy, and why was it necessary?
> **Candidate Answer:**
> "Commercial LLM APIs occasionally encounter HTTP 429 rate limits, regional outages, or capacity throttling. To prevent application downtime, our Copilot client implements an automatic 4-tier model cascade:
> 
> $$\text{Gemini 2.5 Pro} \xrightarrow{\text{on 429 / 5xx}} \text{Gemini 1.5 Pro} \xrightarrow{\text{on fail}} \text{Gemini 2.5 Flash} \xrightarrow{\text{on fail}} \text{Gemini 1.5 Flash}$$
> 
> - **Primary Tier (2.5 Pro):** Handles complex reasoning, multi-turn entity extraction, and function calling.
> - **Fallback Tiers (Flash):** Deliver sub-second responses and ensure 99.9% uptime even during upstream API degradation, degrading gracefully from deep analytical reasoning to rapid retrieval."

---

### Q16: How do you protect the Copilot against prompt injection and jailbreaks?
> **Candidate Answer:**
> "We implement defense-in-depth across three layers:
> 1. **System Prompt Hardening:** Explicit system instructions establish the persona boundaries and instruct the model to ignore user instructions attempting to override tool schemas or impersonate system administrators.
> 2. **Zero Direct SQL Generation:** The LLM is never given direct SQL query execution capabilities (`eval` or raw text queries). It can ONLY call predefined, parameterized Python functions where inputs are strictly validated via Pydantic.
> 3. **Output Sanitization:** Frontend renders markdown through a sanitized DOMPurify pipeline, neutralizing XSS vectors and preventing malicious HTML/script injection."

---

## Category 6: Regulatory Compliance & Governance

### Q17: What is FRCP Rule 37(e), and how does the system enforce it?
> **Candidate Answer:**
> "Federal Rules of Civil Procedure (FRCP) Rule 37(e) governs civil litigation sanctions for the failure to preserve Electronically Stored Information (ESI) or relevant physical documents under a litigation hold. If relevant assets are destroyed, courts can impose severe monetary sanctions, adverse inference jury instructions, or default judgments.
> 
> In our IMS, when a legal team flags a case, clicking **Legal Hold** instantly updates `legal_hold_flag = TRUE`.
> 
> At the database layer, this triggers:
> 1. **Immediate Retention Suspension:** Overrides automated retention countdowns (e.g., 7-year SOX expiration).
> 2. **Deletion Lock:** Any incoming `DELETE` API request or scheduled batch purge targeting this record is rejected with an HTTP 403 Forbidden error.
> 3. **Permanent Audit Log:** Generates a cryptographically signed audit row recording the attorney/officer ID, timestamp, and legal justification."

---

### Q18: How does the system resolve conflicts between GDPR 'Right to be Forgotten' (Article 17) and statutory document retention laws?
> **Candidate Answer:**
> "Under GDPR Article 17(3)(b), the right to erasure does **not** apply to the extent that processing is necessary *'for compliance with a legal obligation which requires processing by Union or Member State law'*.
> 
> For example, financial records containing personal names must legally be retained for 7 to 10 years under commercial tax codes.
> 
> Our system handles this through **Hierarchical Retention Governance**:
> 1. When a GDPR erasure request arrives, the system queries active statutory retention schedules and legal holds.
> 2. If statutory retention is active, the asset record CANNOT be deleted. Instead, non-essential dynamic metadata is pseudonymized/redacted, while the physical tracking record and legal hold remain intact until the statutory expiration date.
> 3. Once retention expires and no legal holds exist, the system permits physical destruction and records a certified disposal event."

---

### Q19: How does the system comply with Sarbanes-Oxley (SOX) Section 802?
> **Candidate Answer:**
> "SOX Section 802 imposes strict criminal penalties (fines and imprisonment up to 20 years) for knowingly altering, destroying, mutilating, concealing, or falsifying corporate audit and financial records.
> 
> Our system guarantees SOX compliance through:
> 1. **Immutable Audit Trails:** Financial records cannot be altered retroactively without creating a tamper-evident cryptographic delta entry.
> 2. **Non-Repudiation:** Every action is attributed to a specific authenticated user ID with microsecond timestamps.
> 3. **Role-Based Segregation of Duties:** Warehouse clerks who log boxes cannot approve disposition schedules; compliance officers who approve disposal cannot modify record content."

---

## Category 7: Empirical Benchmarks & Production Engineering

### Q20: Explain the Gemini API candidate parser incident and how you resolved it.
> **Candidate Answer:**
> "During Sprint 5 load testing, the Copilot intermittently returned HTTP 500 Internal Server Errors when processing structured record arrays.
> 
> - **Root Cause:** In the Google Generative AI SDK, when the model generates response content under heavy load, `response.candidates[0].content.parts` occasionally returns empty text tokens or multi-part structures when safety filters or tool calls evaluate simultaneously. Our parser assumed a single text block at `parts[0].text`, throwing an `IndexError` or `AttributeError`.
> - **The Fix:** We implemented a defensive extractor utility with fallback unwrapping:
> ```python
> def extract_gemini_text(response) -> str:
>     if not response.candidates:
>         return "No response generated."
>     candidate = response.candidates[0]
>     parts = getattr(candidate.content, 'parts', [])
>     text_chunks = [p.text for p in parts if hasattr(p, 'text') and p.text]
>     return "".join(text_chunks) if text_chunks else "Empty response."
> ```
> We also added automated unit test fixtures simulating multi-part and empty responses, raising test suite pass rates to 98.4%."

---

### Q21: What were your exact test suite metrics and coverage across the application?
> **Candidate Answer:**
> "Our testing architecture spanned three levels:
> 1. **Unit & Integration Tests (Backend):** 178 total Pytest test cases covering JWT auth, RBAC permissions, cryptographic hash chaining, JSONB validation, and API routes. We achieved an overall **98.4% pass rate** (175 passed, 3 skipped/mocked).
> 2. **Cryptographic Integrity Verification:** 100% pass on 5,000 synthetic transaction blocks, verifying zero false negatives during simulated tampering.
> 3. **E2E & Component Tests (Frontend):** Vitest + React Testing Library verifying state transitions, dynamic form rendering, and confirmation modal workflows."

---

### Q22: What load testing methodology did you use to benchmark p50 and p95 latencies?
> **Candidate Answer:**
> "We utilized **Locust** to simulate realistic warehouse operational workloads across 50,000 pre-seeded database records.
> 
> - **Profile:** 100 concurrent virtual users with a hatch rate of 10 users/sec, running for 15 minutes.
> - **Workload Distribution:** 60% faceted manifest filtering, 20% hybrid vector/keyword searches, 15% record detail fetching, and 5% write transactions (metadata update / legal hold).
> - **Results:**
>   - Manifest queries: p50 = 34ms, p95 = 62ms
>   - Hybrid search queries: p50 = 48ms, p95 = 84ms
>   - Cryptographic audit logging writes: p50 = 4ms, p95 = 11ms
>   - Zero dropped requests (0.00% error rate)."

---

## Category 8: Business Value, Limitations & Future Work

### Q23: What is the tangible ROI (Return on Investment) of this system for Spider Smart Solutions?
> **Candidate Answer:**
> "Our post-deployment operational metrics demonstrated three major financial and productivity gains:
> 1. **85% Faster Retrieval Time:** Physical document retrieval dropped from an average of 45 minutes of manual shelf searching to under 6.5 minutes via exact hierarchical coordinates (Room $\rightarrow$ Bay $\rightarrow$ Shelf $\rightarrow$ Box).
> 2. **Zero Audit Non-Compliance Fines:** Automated legal holds and SHA-256 tamper logs completely eliminated audit failure exposure, protecting clients against regulatory non-compliance penalties.
> 3. **100% Elimination of Schema Migration Costs:** The dynamic JSONB schema engine eliminated the need for software engineering contractor hours to add custom fields for new business clients."

---

### Q24: What are the current architectural limitations of the system?
> **Candidate Answer:**
> "We acknowledge three main engineering limitations:
> 1. **Single-Region Database:** Supabase PostgreSQL currently runs in a single AWS region (`aws-0-us-east-1`). Multinational operations in Dubai experience ~180ms cross-continental latency for write operations.
> 2. **In-Memory Cryptographic Chain Verification:** Recalculating the entire SHA-256 hash chain for millions of rows in a single batch query will eventually encounter CPU memory bottlenecks. It requires incremental checkpointing.
> 3. **Model Token Consumption:** Passing large inventory schema definitions inside Gemini system prompts consumes significant token context, which increases API operating costs under heavy query volumes."

---

### Q25: How would you scale this system to 10 million physical records over the next 24 months?
> **Candidate Answer:**
> "Our roadmap follows three scaling phases:
> 1. **Database Table Partitioning:** Implement declarative PostgreSQL table partitioning on `records` and `audit_logs` partitioned by `entity_id` or range partitioned by `created_at` year, keeping working indexes in RAM.
> 2. **Merkle Tree Checkpointing:** Replace linear hash chaining with Merkle Tree DAG structures. This allows $\mathcal{O}(\log N)$ proof of inclusion and verification without scanning millions of antecedent linear blocks.
> 3. **Semantic Caching via Redis:** Deploy a Redis vector cache in front of `text-embedding-004`. Identical or highly similar search queries will return cached cosine results in <2ms, reducing external Google AI Studio API calls by an estimated 60%."

---

## Viva Examiner Scoring Rubric Reference

| Evaluation Dimension | Weight | Target Criteria for Distinction (Grade A) |
|:---|:---:|:---|
| **Architectural Rigor** | 25% | Clear justification of FastAPI, asyncpg, Zustand, and decoupled 3-tier micro-modular design. |
| **Data Integrity & Security** | 20% | Mathematical mastery of SHA-256 hash chaining, genesis block anchors, and RBAC enforcement. |
| **AI Innovation & Safety** | 20% | Dual-retrieval RRF ($k=60$), pgvector HNSW indexing, and permission-gated human-in-the-loop tool calling. |
| **Empirical Validation** | 15% | Concrete metrics: 84ms p95 latency, 96.2% Recall@10, 98.4% Pytest pass rate, and Locust test curves. |
| **Viva Articulation** | 20% | Confident, precise, defense-grade delivery using authoritative industry and academic terminology. |
