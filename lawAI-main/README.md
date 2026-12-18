# AI Personal Lawyer (India MVP)

An intelligent, zero-hallucination Legal Information Assistant built specifically for Indian Law. It provides users with highly factual, strictly cited legal information, utilizing a custom Retrieval-Augmented Generation (RAG) architecture.

## 🚀 The Problem
Legal information in India is largely inaccessible to the common person due to complex jargon, vast disconnected databases, and expensive consultations. While LLMs are accessible, they frequently hallucinate legal advice or cite non-existent/foreign laws, making them dangerous for legal use.

This project solves that by replacing the LLM's parametric memory with a **Strict RAG** system that queries an embedded database of verified Indian laws (like the Bharatiya Nyaya Sanhita). 

## 🏗️ Architecture

```
User Query  -->  Crisis Router (Checks for Emergency)  -->  If Crisis: Stream Immediate Rights
      |
      ↓ (General Query)
Generate Embedding (Gemini text-embedding-004)
      |
      ↓
Vector Similarity Search (Supabase pgvector)  -->  Retrieve Top 5 Relevant Law Sections
      |
      ↓
Context Injection (Format into LLM System Prompt)
      |
      ↓
LLM Generation (Gemini 3.5 Flash, temp=0.0)  -->  Strictly cited answer
      |
      ↓
Real-Time SSE Streaming to Client
```

## 🛠️ Tech Stack

| Technology | Why We Chose It |
|---|---|
| **FastAPI (Python)** | High-performance backend with native support for `async/await` and Server-Sent Events (SSE) streaming. |
| **Gemini APIs** | `text-embedding-004` for high-quality embeddings, and `gemini-3.5-flash` for fast, intelligent generation. |
| **Supabase (PostgreSQL + pgvector)** | Provides relational database storage + semantic vector search in a single platform, eliminating the need for a separate database (like Pinecone). |
| **Pydantic** | Out-of-the-box data validation to ensure the API only accepts properly formatted requests. |

## 🔑 Key Engineering Decisions

- **Strict RAG over Raw Prompting:** We do not trust the LLM's internal memory. Every answer must be drawn entirely from our retrieved Supabase context, significantly reducing hallucination risk.
- **Similarity Thresholding:** If the vector search returns laws with a similarity score of `< 0.70`, the system aborts the LLM call entirely and returns a fallback message. This prevents the AI from confidently making up answers to off-topic questions.
- **Server-Sent Events (SSE):** Legal answers are generated word-by-word (streamed) rather than waiting for a full completion. This drops the perceived latency to near zero, providing a ChatGPT-like instant experience.
- **Crisis Routing:** Before hitting the heavy RAG loop, a fast LLM call checks if the user is in immediate danger (e.g., being arrested). If so, it bypasses the DB search and instantly streams constitutional rights.

## 📡 API Documentation

### `POST /legal-query`
The primary chat endpoint.
**Payload:**
```json
{
  "user_id": "test1234",
  "region": "India",
  "question": "What is the punishment for murder?"
}
```
**Response:** Server-Sent Events (SSE) streaming tokens of the response.

### `POST /api/ingest`
Upload raw `.txt` files of Indian Acts to automatically chunk, embed, and store them in the Supabase vector database.
**Form Data:**
- `file`: The text file upload.
- `act_name`: The name of the Act (e.g., "Bharatiya Nyaya Sanhita").

### `POST /api/analyze-contract`
Upload a `.pdf` contract to have it analyzed against Indian Law using RAG.
**Form Data:**
- `file`: The PDF file upload.
- `question`: What to look for (e.g., "Does this violate labor laws?").

## 💻 Local Setup Instructions

1. Clone the repository.
2. Create a virtual environment: `python -m venv venv` and activate it.
3. Install dependencies: `pip install -r requirements.txt`
4. Set up your `.env` file with `GEMINI_API_KEY`, `SUPABASE_URL`, and `SUPABASE_KEY`.
5. Run the Supabase SQL scripts in your dashboard to create the `indian_laws` table and `match_laws` RPC.
6. Start the server: `fastapi dev`
7. (Optional) Run `python ingestion/pipeline.py` to seed the database with the sample BNS text.
