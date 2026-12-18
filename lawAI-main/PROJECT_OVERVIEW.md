# 🏛️ AI Personal Lawyer (India MVP) — Project Overview

Welcome to the **AI Personal Lawyer** project! This guide is written in simple language to help you understand exactly how this application works from the ground up, even if you are completely new to it.

---

## 1. The Language & Tech Stack
This backend is built using **Python** (version 3.11+). Python is the industry standard for AI applications because of its rich ecosystem of data processing and machine learning libraries.

Here are the key tools/technologies used:
*   **FastAPI:** A modern, high-performance web framework for Python. It handles incoming web requests (endpoints) and supports asynchronous (`async/await`) code. It also makes it easy to stream responses back to the user in real-time.
*   **Supabase (PostgreSQL + pgvector):** A database that stores both the text of the laws (like sections, acts) and their mathematical representations (vectors) for quick search.
*   **OpenRouter API:** A service used to talk to the Large Language Model (LLM). It is configured to automatically select the best model (using `openrouter/auto`) and runs with `temperature=0.0` (which makes the AI strictly factual and less creative, reducing "hallucinations").
*   **SentenceTransformers (`all-mpnet-base-v2`):** A lightweight AI model that runs locally on the machine to convert text sentences into vectors (lists of numbers).

---

## 2. Overall Project Architecture
The project structure is neat and modular. Here is where everything lives:

*   `main.py`: The entry point. It defines the API routes (like `/legal-query`, `/api/ingest`, `/api/analyze-contract`).
*   `core/`: Contains the heart of the AI logic:
    *   [llm.py](file:///d:/lawAI-main/lawAI-main/core/llm.py): Connects to OpenRouter and defines system prompts (personas) for the AI.
    *   [retriever.py](file:///d:/lawAI-main/lawAI-main/core/retriever.py): Logic to search the Supabase database for relevant laws based on the user's question.
    *   [orchestrator.py](file:///d:/lawAI-main/lawAI-main/core/orchestrator.py): Coordinates the RAG process (retrieves the laws, checks similarity, and sends them to the LLM).
*   `router/`:
    *   [classifier.py](file:///d:/lawAI-main/lawAI-main/router/classifier.py): A "gatekeeper" that inspects incoming user messages and classifies them (Emergency/Crisis vs. General chat vs. Actual law query).
*   `ingestion/`:
    *   [pipeline.py](file:///d:/lawAI-main/lawAI-main/ingestion/pipeline.py): The background pipeline that imports new raw text files, splits them into logical chunks, embeds them, and uploads them to Supabase.
*   `tools/`:
    *   [pdf_parser.py](file:///d:/lawAI-main/lawAI-main/tools/pdf_parser.py): A simple helper tool to extract text from uploaded PDF files (like contracts).

---

## 3. Where is the Data Picked From?

Legal information (like the **Bharatiya Nyaya Sanhita - BNS**) is stored inside a **Supabase Vector Database** table called `indian_laws`.

### How does the database get the data?
1.  **Manual Seeding:** You can run `python ingestion/pipeline.py` locally to process the sample file `bns_sample.txt` and populate the database.
2.  **Dynamic Ingest Endpoint (`/api/ingest`):** Admin users can upload any text or PDF file (e.g. a new amendment or ruling). The API:
    *   Reads the text from the file (using the PDF parser if it is a PDF).
    *   Chunks the document by matching section numbers (e.g. `1. `, `2. `) using Regex.
    *   Generates a vector embedding for each section.
    *   Saves the text and the vectors into Supabase.
3.  **Direct Upload (`/api/analyze-contract`):** For contract analysis, the user uploads their own PDF contract. The text of this contract is extracted in real-time and combined with related laws search results to find issues.

---

## 4. What is RAG and How Does it Work Here?

**RAG** stands for **Retrieval-Augmented Generation**. 

Normally, Large Language Models (LLMs) answer questions using their internal memory, which can lead to "hallucinations" (making up fake laws or citing foreign laws). **RAG solves this** by searching a trusted database for the correct law *first*, then giving that law to the LLM and telling it: *"Only answer the question using this text."*

### Step-by-Step RAG Flow in this Project:

```
[User Question]
       │
       ▼
┌────────────────────────┐
│    Crisis Classifier   │
└──────────┬─────────────┘
           │
           ├─► (CRISIS) ──────► Bypasses database, streams standard rights instantly.
           │
           ├─► (GENERAL CHAT) ──► Skips DB search, does a simple LLM chat.
           │
           └─► (LEGAL QUERY)
                   │
                   ▼
┌────────────────────────┐
│   Generate Embedding   │ (Converts question to numbers via SentenceTransformer)
└──────────┬─────────────┘
                   │
                   ▼
┌────────────────────────┐
│     Vector Search      │ (Queries Supabase `match_laws` RPC for top 5 sections)
└──────────┬─────────────┘
                   │
                   ▼
┌────────────────────────┐
│    Similarity Check    │ (Is similarity >= 0.30?)
└──────────┬─────────────┘
           │
           ├──► [YES] ──► Inject retrieved laws as the "Source of Truth" context
           │
           └──► [NO]  ──► Context is left empty (instructs AI to use general knowledge with warnings)
                   │
                   ▼
┌────────────────────────┐
│   Construct Prompt     │ (Combines System Prompt + Context + Chat History + Question)
└──────────┬─────────────┘
                   │
                   ▼
┌────────────────────────┐
│    OpenRouter LLM      │ (Generates final answer with temp=0.0)
└──────────┬─────────────┘
                   │
                   ▼
┌────────────────────────┐
│  Server-Sent Events    │ (Streams the answer back word-by-word in real-time)
└────────────────────────┘
```

### Detailed Breakdown of the Steps:

1.  **Query Classification (`classifier.py`):**
    When the user submits a message, before running database queries, the system asks the LLM to categorize the message.
    *   **CRISIS:** If the query is an emergency (e.g., "I'm being arrested right now!"), searching the database takes too long. The system immediately outputs the `CRISIS_RESPONSE` (a pre-written, 100% reliable list of constitutional rights).
    *   **GENERAL_CHAT:** If the user just says "Hello" or asks "Who are you?", the system answers directly without searching the database.
    *   **LEGAL_QUERY:** If it is a normal law question, it triggers the full RAG process.

2.  **Embedding Generation (`pipeline.py`):**
    The user's query is converted into a vector (a list of numbers) representing its semantic meaning using `SentenceTransformer('all-mpnet-base-v2')`. For example, the sentence *"What is the penalty for stealing?"* is converted into a vector.

3.  **Vector Similarity Search (`retriever.py`):**
    The system queries Supabase via the `match_laws` function. Supabase performs a mathematical comparison (cosine similarity) between the query vector and the pre-computed vectors of the laws stored in the database. It returns the top 5 most conceptually relevant sections.

4.  **Similarity Thresholding & Context Formatting (`orchestrator.py`):**
    The system inspects the top matching result.
    *   If the similarity is **`>= 0.30`**, the matching laws are formatted into a text context.
    *   If the similarity is **`< 0.30`** (meaning the database doesn't have relevant laws for this topic), no context is injected.

5.  **Context Injection & Prompt Design (`llm.py`):**
    If context is found, it is injected into the `SYSTEM_PROMPT` under `SOURCE OF TRUTH — RETRIEVED LAWS`. The LLM is ordered to follow strict instructions:
    *   It must use this source of truth as its primary reference.
    *   It must explicitly cite the section and act names (e.g., `[Section 302, Bharatiya Nyaya Sanhita]`).
    *   It must end legal replies with a liability disclaimer: *"This is legal information, not legal advice..."*
    *   It incorporates the previous message history so it remembers what was said earlier in the conversation.

6.  **Streaming Generation (`main.py`):**
    The FastAPI backend requests a streaming completion from OpenRouter. As the LLM returns words, FastAPI uses **Server-Sent Events (SSE)** to stream the tokens to the frontend client in real-time, providing a smooth, near-instant user experience.
