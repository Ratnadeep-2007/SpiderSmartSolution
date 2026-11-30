# 02: System Architecture & Technology Stack

---

## 1. High-Level Component Architecture (Decoupled 3-Tier Design)

SpiderSmart IMS is architected as an enterprise-grade, decoupled three-tier micro-modular platform designed for horizontal scalability, zero-trust cryptographic auditability, and sub-200ms query responsiveness.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                       PRESENTATION TIER (CLIENT)                            │
│  React 19 (SPA)  │  TypeScript  │  Vite  │  Tailwind CSS  │  shadcn/ui      │
│  Zustand (Store) │  React Hook Form + Zod │  Lucide Icons │  Recharts       │
└──────────────────────────────────────┬──────────────────────────────────────┘
                                       │ HTTPS / JSON (Bearer JWT Auth)
                                       ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                 APPLICATION GATEWAY & LOGIC TIER (SERVER)                   │
│  FastAPI (Python 3.13)  │  Pydantic v2 (Validation)  │  SQLAlchemy 2.0 Async│
│  JWT Authentication     │  RBAC Authorization Engine │  Audit Chain Service │
│  RRF Fusion Ranker      │  Background Task Workers   │  OpenAPI 3.1 Spec    │
└───────────────────┬──────────────────────────────────┬──────────────────────┘
                    │                                  │
    Tool Calling    │                                  │ Async SQL Queries /
    & Fallbacks     ▼                                  ▼ Connection Pool
┌───────────────────────────────┐     ┌───────────────────────────────────────┐
│     FRONTIER AI ENGINE        │     │     DATABASE PERSISTENCE TIER         │
│  Google Gemini 2.5 Pro        │     │  Supabase PostgreSQL 15               │
│  Gemini 1.5 Pro / 2.5 Flash   │     │  pgvector Extension (HNSW Index)      │
│  Structured Tool Calling      │     │  tsvector (BM25 Full-Text Index)      │
│  Multi-Model Cascade Fallback │     │  Immutable Append-Only Audit Ledger   │
└───────────────────────────────┘     └───────────────────────────────────────┘
```

---

## 2. Exhaustive Technology Stack & Selection Rationale

Every component of the technology stack was selected to solve specific enterprise requirements:

| Architectural Tier | Selected Technology | Version | Engineering Selection Rationale | Alternatives Considered & Why Rejected |
| :--- | :--- | :--- | :--- | :--- |
| **Client Core** | **React** | **19.0.0** | Concurrent rendering, compiler optimization, instantaneous UI transitions, and component reusability. | *Angular / Vue:* Slower startup, heavier bundle sizes, smaller ecosystem for UI component blocks. |
| **Language** | **TypeScript** | **5.5+** | End-to-end type safety, compile-time error detection, and strict database-aware schema typing. | *JavaScript:* High risk of runtime `undefined` errors during complex multi-nested inventory operations. |
| **Build Tool** | **Vite** | **5.x** | Lightning-fast Hot Module Replacement (HMR) and optimized Rollup-based tree-shaking production builds. | *Webpack / CRA:* Deprecated tooling, slow dev compilation (>15s cold start vs <300ms on Vite). |
| **Design System** | **Tailwind CSS + shadcn/ui** | **3.4+** | Atomic, zero-runtime CSS bundle overhead with accessible Radix UI primitives and dynamic light/dark theming. | *Material UI (MUI):* Heavy runtime CSS-in-JS performance bottlenecks with rigid design customization. |
| **State Management** | **Zustand** | **4.5+** | Lightweight (<1KB), unopinionated global state without boilerplate; eliminates unnecessary React re-renders. | *Redux Toolkit:* Excessive boilerplate (actions, reducers, dispatchers) for inventory UI state. |
| **Form Engine** | **React Hook Form + Zod** | **7.x / 3.x** | Uncontrolled form inputs minimizing re-renders, paired with schema-first runtime validation. | *Formik:* Performance lag when rendering dynamic forms with 50+ custom archival metadata fields. |
| **Data Analytics** | **Recharts** | **2.12+** | SVG-based responsive data visualization for warehouse capacity, retention timelines, and audit logs. | *Chart.js:* Canvas-based rendering lacks deep DOM integration and responsive CSS styling. |
| **Backend API** | **FastAPI** | **0.110+** | Native Python async/await non-blocking event loop, automated OpenAPI 3.1 interactive docs, high concurrency. | *Django / Flask:* Synchronous WSGI blocking architecture; significantly lower throughput under concurrent load. |
| **Runtime** | **Python** | **3.13** | Top-tier machine learning and AI ecosystem, improved async event loop performance, robust typing. | *Node.js / Express:* Inferior native scientific computing and vector data manipulation libraries. |
| **Data Serialization**| **Pydantic** | **v2.6+** | Core rewritten in Rust; delivers 5x–15x faster JSON serialization and strict type parsing. | *Marshmallow:* Significantly slower serialization throughput under heavy API payloads. |
| **Persistence Engine**| **Supabase PostgreSQL** | **15.x** | Enterprise ACID compliance, robust foreign key referential integrity, row-level security, managed backups. | *MongoDB:* Lack of strict ACID relational guarantees for evidentiary audit chain integrity. |
| **Async ORM** | **SQLAlchemy 2.0 Async**| **2.0.28** | Asynchronous database connection pooling using `asyncpg`, preventing thread pool starvation under load. | *Django ORM:* Async support remains fragmented and non-native across relation joins. |
| **Vector Engine** | **`pgvector` Extension** | **0.7+** | In-database 768-dimensional dense vector embeddings with HNSW cosine similarity index. | *Pinecone / Milvus:* Introduces external network latency and multi-system data synchronization sync drift. |
| **Primary AI Model** | **Google Gemini 2.5 Pro**| **API** | Frontier multi-modal reasoning, large context window (1M+ tokens), and native structured Tool Calling. | *OpenAI GPT-4o:* Higher API cost per token and less adaptable multi-modal enterprise parameter tuning. |
| **AI Reliability** | **Multi-Model Fallback** | **Cascade** | Automatic cascade fallback (`gemini-2.5-pro` -> `gemini-1.5-pro` -> `gemini-2.5-flash`) ensuring 100% uptime. | *Single-model setup:* Prone to catastrophic service degradation during upstream provider rate limits. |
| **Authentication** | **JWT (HS256) + Bcrypt** | **v4+** | Stateless token authentication with role-based claim verification and cryptographic password hashing. | *Session Cookies:* Difficult to scale across distributed multi-region backend API worker nodes. |

---

## 3. End-to-End Architectural Data Flow

The following sequence diagram showcases how an end-to-end operation flows through the architecture, including security validation, hybrid retrieval, and permission-gated execution:

```mermaid
sequenceDiagram
    autonumber
    actor User as Enterprise Operator / Auditor
    participant React as React 19 Frontend (SPA)
    participant Auth as JWT RBAC Guard
    participant API as FastAPI Backend Gateway
    participant AI as Gemini 2.5 Pro Copilot
    participant Search as RRF Hybrid Search Engine
    participant DB as PostgreSQL 15 (Supabase)
    participant Ledger as SHA-256 Audit Engine

    User->>React: 1. Types Natural Language Query / Scans Barcode
    React->>Auth: 2. Transmit HTTP Request with Bearer JWT
    Auth->>API: 3. Token Verified (Role: Admin / Auditor / User)
    
    alt Read Query (e.g., "Find all HR boxes in Room 4 on legal hold")
        API->>AI: 4a. Forward Query + Active Schema & Tool Definitions
        AI->>API: 5a. Emits Structured Tool Call `search_records(department="HR", room="Room 4", hold=True)`
        API->>Search: 6a. Execute Hybrid Retrieval
        Search->>DB: 7a. Cosine Vector Distance (pgvector) + BM25 tsvector
        DB-->>Search: 8a. Return Top 20 Candidates
        Search-->>API: 9a. Compute Reciprocal Rank Fusion Scores (k=60)
        API-->>AI: 10a. Send Structured Record Payloads
        AI-->>API: 11a. Synthesize Markdown Response & Structured Card Data
        API-->>React: 12a. Render Interactive Record Cards & Barcode Copy Buttons
        React-->>User: 13a. Visual Display of Matching Physical Cartons
    else Mutating Action (e.g., "Place box BOX-SEM-1A2B on legal hold")
        API->>AI: 4b. Forward Mutation Intent
        AI->>API: 5b. Emits Proposed Action Payload `propose_legal_hold(box_barcode="BOX-SEM-1A2B")`
        API-->>React: 6b. Return Confirmation Action Sheet (Dry Run Payload)
        React-->>User: 7b. Display Modal: "Confirm Legal Hold on Box BOX-SEM-1A2B?"
        User->>React: 8b. Click "Confirm Action" Button
        React->>API: 9b. POST /api/v1/records/legal-hold/apply (Explicit Human Authorization)
        API->>DB: 10b. Update `is_on_legal_hold = TRUE` in PostgreSQL
        API->>Ledger: 11b. Generate Hash_N = SHA256(Hash_{N-1} || Action || RecordID || User || Payload)
        Ledger->>DB: 12b. Commit Cryptographic Transaction Block to `audit_logs`
        DB-->>API: 13b. Transaction Confirmed
        API-->>React: 14b. Return Verified Status (Green Tamper-Evident Badge)
        React-->>User: 15b. UI Displays "Action Verified — Cryptographically Chained"
    end
```

---

## 4. Key Architectural Design Principles

1. **Segregation of Concerns:** The presentation layer is 100% decoupled from the backend; all communication occurs over strictly typed RESTful JSON APIs.
2. **Zero-Trust Persistence:** Database mutations never occur without immediate, immutable cryptographic record logging in the audit engine.
3. **Stateless Scalability:** The backend holds no in-memory session state; scaling to multi-container clusters requires zero Redis session synchronization.
4. **Defensive AI Engineering:** The LLM is strictly prohibited from executing SQL queries directly; it can only invoke predefined, schema-validated Python tool handlers.
