# PRODUCT REQUIREMENTS & ARCHITECTURE BLUEPRINT

**Project:** AI Personal Lawyer (India MVP)  
**Version:** 1.0.0  
**Architectural Philosophy:** Decoupled, Highly Scalable, Zero-Hallucination (Strict RAG)

---

## 1. Product Vision & Goal (The PRD)

**The Goal:** To build an AI-powered legal assistant that serves as a "Personal Lawyer" for users navigating the complexities of Indian Law.

**The Constraints (Non-Negotiable):**
- **Zero Hallucination:** The system cannot rely on the LLM's parametric memory. It must strictly cite retrieved laws from a verified database.
- **Liability Protection:** The AI must maintain a strict persona, clearly stating it provides "legal information, not legal advice," mitigating Unauthorized Practice of Law risks.
- **Dynamic Updatability:** The knowledge base (laws, precedents, case files) must be uploadable via a UI/Dashboard. Adding new laws must never require code changes or server restarts.
- **Adaptive Tooling:** The architecture must support seamless integration of future capabilities (e.g., Voice, Contract Drafting) without breaking the core chat engine.

---

## 2. Core Features

### Phase 1: MVP
- **Strict RAG Chat Interface:** Users ask legal questions; the AI searches the database, injects the real laws into its context, and answers with explicit citations (e.g., `[Section 302, BNS]`).
- **Dynamic Knowledge Ingestion:** An admin interface allowing authorized users to upload PDFs/TXT files of new laws or case documents. The system automatically chunks, embeds, and stores them in the vector database.
- **Document Analysis:** Users can upload contracts/leases. The AI reads the document, cross-references it with Indian Contract Law in the database, and flags illegal clauses.

### Phase 2: Future Scaling
- **Crisis Routing:** Lightning-fast classification of urgent prompts (e.g., "I am being arrested") that bypasses heavy document search to instantly stream constitutional rights.
- **Real-Time Voice:** Converting the text-based pipeline into a low-latency WebRTC audio stream for phone-call-style legal assistance.
- **Multi-Region Support:** Structuring the database with region tags to easily expand to US/UK law.

---

## 3. The Scalable Architecture Design

To achieve infinite scalability, the system is split into two isolated layers. This prevents the heavy AI computations from crashing the web server during high traffic.

### A. The UX & API Gateway (Node.js / Express)
**Role:** The traffic controller. It handles everything except AI.

**Responsibilities:**
- User Authentication & Session Management.
- Rate limiting (preventing API abuse).
- Fetching chat history from the standard database.
- Routing AI requests to the Python engine and proxying the streaming text back to the frontend.

### B. The AI & RAG Engine (Python / FastAPI)
**Role:** The heavy lifter. It is isolated to dedicate 100% of its compute to vector math and LLM orchestration.

**Responsibilities:**
- **The Orchestrator:** Manages the LangChain/Custom routing loops.
- **The Retriever:** Converts user queries into vectors and performs similarity searches against the Supabase pgvector database.
- **The Ingestion Pipeline:** Processes uploaded PDFs, applies structure-aware chunking (keeping legal Sections intact), and generates embeddings.

---

## 4. Dynamic Knowledge Ingestion (Zero-Code Updates)

To ensure you never have to change code to add new laws, the architecture includes an Automated Ingestion Pipeline.

**How it works dynamically:**
1. **Admin Upload:** You log into an Admin Dashboard and upload a PDF of a new Supreme Court ruling.
2. **Node.js Handoff:** The frontend sends the PDF to Node.js, which securely passes the file buffer to the Python API (`POST /api/ingest`).
3. **Python Processing:** 
   - Text is extracted from the PDF.
   - A Regex-based chunker splits the text by logical legal boundaries (e.g., splitting by "Section", "Article", or "Clause").
   - Python calls the embedding model (e.g., `text-embedding-3-small`) to convert each chunk into a vector.
4. **Database Storage:** Python runs an `INSERT` command to save the text and vectors into Supabase.
5. **Instant Availability:** The very next time a user asks a question, the vector search will instantly include this new law. Zero code deployments required.

---

## 5. Adaptive Plugin Registry (Future-Proofing)

To add new tools (like a "Citation Verifier" or "Web Researcher") in the future without breaking the app, we use a Dynamic Plugin Pattern.
- The Python `core/orchestrator.py` does not hardcode its tools.
- It dynamically reads from a `tools/` directory on boot.
- To add a new tool later, you simply drop a new `.py` file (with a defined JSON Schema) into that folder. The orchestrator automatically registers it and exposes it to the LLM.

---

## 6. The Technology Stack

| Layer | Technology | Purpose |
| :--- | :--- | :--- |
| **Frontend** | React (Vite) + Tailwind + Zustand | High-performance, glassmorphic UI; manages chat streaming state. |
| **Auth** | Clerk | Enterprise-grade user authentication and JWT generation. |
| **Gateway** | Node.js + Express (TypeScript) | Scalable HTTP server, JWT validation, rate limiting, and SSE proxy. |
| **AI Engine** | Python + FastAPI | High-speed async server for heavy AI workloads and orchestration. |
| **Vector DB** | Supabase (PostgreSQL + pgvector) | Unified database for user relational data AND vector embeddings. |
| **AI Models** | Groq / Gemini (MVP) -> OpenAI | High-speed reasoning, semantic embeddings, and strict RAG generation. |