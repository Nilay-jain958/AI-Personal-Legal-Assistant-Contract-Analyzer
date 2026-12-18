# 🏛️ Python Mastery Guide — AI Personal Lawyer (India)
**Your zero-to-confident roadmap. No vibe coding. Every line typed by you.**

---

## 📌 How to Use This Guide

> **One Rule:** Read → Understand → Type yourself → Break it → Fix it.
> After each day, write 5 lines in plain English: *"Today I built X, it works by doing Y, I struggled with Z."*
> That habit alone will make you 3x more confident in any interview or investor meeting.

**Time per day:** 5–6 hours
**Total duration:** 21 focused days
**End result:** A deployed, working AI Legal Assistant you fully understand and can explain to anyone.

---

## 🗺️ The Big Picture (Read This First)

Before writing a single line, understand what you are building and why each piece exists.

```
User types question
       ↓
[ React Frontend ]  ← You already know this
       ↓  (HTTP POST)
[ FastAPI Python Server ]  ← Week 1 focus
       ↓
[ Supabase Vector DB ]  ← Week 2 focus
       ↓  (Retrieved Laws injected)
[ LLM (Groq/OpenAI) ]  ← Week 3 focus
       ↓  (Streamed back)
[ Answer with Citations ]
```

Every day maps to one box in this diagram. You are not learning random Python — you are building this specific system, concept by concept.

---

## ⚙️ Pre-Setup (Do This Before Day 1)

Install these tools on your machine before starting:

| Tool | Why |
|------|-----|
| Python 3.11+ | Your AI engine language |
| VS Code | Code editor |
| Postman or Thunder Client | Test your APIs without a frontend |
| Git | Version control — commit every day |
| Supabase account | Free — your vector database |
| Groq account | Free — blazing fast LLM API |

Create your project folder structure now:
```
legal-ai-python/
├── main.py              ← FastAPI server entry point
├── .env                 ← API keys (never commit this)
├── requirements.txt     ← Python dependencies
├── core/
│   ├── llm.py           ← LLM connection logic
│   ├── retriever.py     ← Vector search logic
│   └── orchestrator.py  ← Combines retriever + LLM
├── ingestion/
│   └── pipeline.py      ← PDF processing + embedding
├── tools/
│   └── pdf_parser.py    ← PDF text extraction
└── router/
    └── classifier.py    ← Crisis vs normal routing
```

> **Git habit:** Run `git add . && git commit -m "Day X done"` at the end of every single day.

---

---

# 📅 WEEK 1 — The Python Server & Real-Time Streaming

**Goal:** Build a working FastAPI server that connects to an LLM and streams text back to the user in real time.

---

## Day 1 — Python Environment & The Async Mindset

### 🧠 What to Learn Today

**Virtual Environments (`venv`)**
Python projects can conflict with each other if they share packages. A virtual environment is an isolated bubble — packages installed inside it don't affect anything outside.

Read these (not copy-paste — read and understand):
- https://docs.python.org/3/library/venv.html
- https://fastapi.tiangolo.com/tutorial/first-steps/
- https://docs.python.org/3/library/asyncio.html (just the introduction section)

**Async vs Sync — The Core Concept**
Imagine a restaurant. A synchronous waiter takes one order, goes to the kitchen, waits there, comes back, then takes the next order. An asynchronous waiter takes order 1, hands it to the kitchen, immediately takes order 2, hands it, takes order 3 — and picks up whichever dish is ready first.

In code: `async def` + `await` = your server handles thousands of users without freezing because while waiting for the LLM to reply, it serves other users.

```python
# SYNC — server freezes for 3 seconds, can't handle other requests
import time
def slow_function():
    time.sleep(3)
    return "done"

# ASYNC — server stays free, handles other requests during the wait
import asyncio
async def slow_function():
    await asyncio.sleep(3)  # "await" = pause THIS function, keep server running
    return "done"
```

### 🛠️ Action Item

1. Open your terminal in your project folder
2. Run these commands (type them, don't paste):
```bash
python -m venv venv
source venv/bin/activate        # Mac/Linux
# venv\Scripts\activate         # Windows
pip install fastapi uvicorn python-dotenv
pip freeze > requirements.txt
```
3. Create your `.env` file:
```
GROQ_API_KEY=your_key_here
SUPABASE_URL=your_url_here
SUPABASE_KEY=your_key_here
```
4. Create `main.py` and write (type!) a Hello World FastAPI server
5. Run it: `uvicorn main:app --reload`
6. Open `http://localhost:8000` in browser — you should see a response

### ✅ Done When
- Server runs without errors
- You can explain to yourself: *"Why do we use async def instead of def in FastAPI?"*

### 📝 End of Day Journal (5 lines)
Write in plain English what async means in your own words. Future-you preparing for interviews will thank you.

---

## Day 2 — FastAPI Routing & Pydantic Validation

### 🧠 What to Learn Today

**Pydantic — Your Data Bouncer**
Pydantic is a library that validates incoming data automatically. Think of it as a bouncer at a club — if the data doesn't have the right shape, it gets rejected before it even reaches your code.

Read:
- https://fastapi.tiangolo.com/tutorial/body/
- https://docs.pydantic.dev/latest/concepts/models/

```python
from pydantic import BaseModel

# This defines EXACTLY what shape incoming data must have
class LegalQuery(BaseModel):
    question: str           # Required — must be a string
    region: str = "India"   # Optional — defaults to "India" if not provided
    user_id: str            # Required — must be a string

# If someone sends a request WITHOUT "question", FastAPI auto-rejects it
# with a clear error message. You write zero validation code yourself.
```

**HTTP Methods — GET vs POST**
- `GET` = fetch/read data (no body, params in URL)
- `POST` = send/create data (has a body with JSON)
Your chat endpoint will be POST because the user is sending a question.

### 🛠️ Action Item

In `main.py`, write:
1. A Pydantic model called `LegalQuery` with fields: `question` (str), `region` (str, default "India"), `user_id` (str)
2. A `POST /api/chat` endpoint that accepts this model
3. For now, just return `{"received": query.question, "region": query.region}`
4. Test it in Postman — send a POST request with JSON body, then send one WITHOUT the `question` field and observe the auto-rejection

### ✅ Done When
- Endpoint accepts valid requests and returns a response
- Invalid requests (missing fields) are auto-rejected with a 422 error
- You can explain: *"What happens if I don't send `question` in the body?"*

---

## Day 3 — The Liability System Prompt & LLM Connection

### 🧠 What to Learn Today

**System Prompts — Giving Your AI a Persona**
Every LLM request has two parts:
- `system` prompt: Instructions that define WHO the AI is and HOW it behaves
- `user` prompt: The actual question

The system prompt is the most important engineering decision in your app. It is what prevents your AI from hallucinating, giving dangerous advice, or going off-topic.

Read:
- https://console.groq.com/docs/quickstart (Groq API docs)
- https://platform.openai.com/docs/guides/prompt-engineering (Prompt engineering guide)

**The Liability Persona — Why It Matters**
Your app gives legal information. If your AI says "You WILL win this case" and the user loses, you could face legal trouble. The system prompt must make the AI:
1. Always say it provides "information, not advice"
2. Never make definitive predictions
3. Always cite the source law it is referencing

### 🛠️ Action Item

Create `core/llm.py`. Write:
1. A function that loads your GROQ_API_KEY from `.env`
2. A `SYSTEM_PROMPT` constant string that establishes the persona:
   - You are a legal information assistant for Indian Law
   - You provide information, not legal advice
   - You must always cite the specific Act and Section
   - You must never make predictions about case outcomes
   - If you don't know something, say "I cannot find this in my current database"
3. A basic function `ask_llm(question: str)` that sends a message to Groq and returns the full response
4. Call it from your `/api/chat` endpoint and return the LLM's answer

### ✅ Done When
- Ask your API: "What is Section 302 of IPC?"
- The AI responds with legal context AND includes the disclaimer
- You can explain: *"Why is the system prompt more important than the user prompt?"*

---

## Day 4 — Python Generators & The `yield` Keyword

### 🧠 What to Learn Today

**This is the most important CS concept of Week 1. Do not rush this day.**

**What is a Generator?**
A normal function computes everything, stores it in memory, then returns it all at once. A generator computes one item, yields it immediately, pauses, then computes the next item when asked.

Think of it like this:
- Normal function = printing an entire book, then handing it to you
- Generator = reading you the book one sentence at a time

```python
# Normal function — computes everything, returns at the end
def get_words():
    return ["Hello", "I", "am", "your", "lawyer"]

# Generator — yields one word at a time, pauses between each
def stream_words():
    words = ["Hello", "I", "am", "your", "lawyer"]
    for word in words:
        yield word  # Pause here, give this word, resume when asked for next

# How you use it:
for word in stream_words():
    print(word)  # Prints one word at a time
```

**Why does this matter for your app?**
When you call Groq/OpenAI, you can receive the response word-by-word as it's generated instead of waiting for the complete response. This makes your app feel instant. Users see text appearing in real-time.

Read:
- https://docs.python.org/3/howto/functional.html#generators
- https://realpython.com/introduction-to-python-generators/

### 🛠️ Action Item

Create a scratchpad file `test_generators.py`. Write:

1. A regular function that returns a list of 10 words with `time.sleep(0.2)` between each — call it and notice you wait for ALL words before seeing any
2. An `async` generator using `yield` and `asyncio.sleep(0.2)` — iterate over it and notice words appear one by one
3. Write in comments: *"The difference I observed is..."*

This is purely a learning exercise. No server, no API calls — just Python in a file.

### ✅ Done When
- You can see and explain the difference in behavior between the two approaches
- You can answer: *"Why would a user prefer streaming over waiting?"*

---

## Day 5 — Server-Sent Events (SSE) — Real-Time Streaming to Frontend

### 🧠 What to Learn Today

**What are Server-Sent Events?**
Normal HTTP: Client asks → Server answers → Connection closes.
SSE: Client asks → Server keeps connection open → Server sends multiple chunks over time → Connection closes when done.

This is how ChatGPT's text appears word by word. You are building the same thing.

Read:
- https://fastapi.tiangolo.com/advanced/custom-response/#streamingresponse
- https://developer.mozilla.org/en-US/docs/Web/API/Server-sent_events/Using_server-sent_events

**The SSE Format**
Every chunk you send must be formatted exactly like this:
```
data: {"token": "Hello"}\n\n
data: {"token": " I"}\n\n
data: {"token": " am"}\n\n
data: [DONE]\n\n
```
The double newline `\n\n` is mandatory — it tells the browser "this chunk is complete."

### 🛠️ Action Item

Update `core/llm.py`:
1. Add a NEW function `stream_llm(question: str)` that uses Groq's streaming API
   - Groq supports streaming — read their docs for `stream=True`
   - This function should be an `async generator` that `yield`s each token
2. Update your `/api/chat` endpoint in `main.py`:
   - Import `StreamingResponse` from FastAPI
   - Create an inner `async generator` function that formats each token as `data: {token}\n\n`
   - Return `StreamingResponse(generator, media_type="text/event-stream")`
3. Test in terminal: `curl -N -X POST http://localhost:8000/api/chat -H "Content-Type: application/json" -d '{"question":"What is murder under Indian law?","user_id":"test1"}'`
   - You should see text appearing word by word in your terminal

### ✅ Done When
- You see streamed text in terminal, word by word
- You can explain: *"What is the difference between StreamingResponse and a normal JSONResponse?"*

---

---

# 📅 WEEK 2 — The Legal Knowledge Base (Vector Database)

**Goal:** Remove the LLM's built-in (often wrong) knowledge. Build a database of real Indian laws that the AI reads before answering.

---

## Day 6 — Vector Math & Supabase Setup

### 🧠 What to Learn Today

**What are Embeddings?**
An embedding converts text into a list of numbers (a vector). Texts with similar *meaning* will have vectors that are mathematically close to each other — even if they use different words.

Example:
- "What is the punishment for theft?" → [0.23, -0.87, 0.45, ...]
- "Section 379 IPC — Whoever commits theft..." → [0.21, -0.85, 0.47, ...]
These two vectors are CLOSE → search will find Section 379 when user asks about theft.

**Cosine Distance**
The way we measure "closeness" between two vectors. Distance of 0 = identical meaning. Distance of 1 = completely unrelated.

```
User question vector  →  [0.23, -0.87, 0.45]
Law Section A vector  →  [0.21, -0.85, 0.47]  ← Distance: 0.02 (very close)
Law Section B vector  →  [0.99,  0.12, -0.33]  ← Distance: 0.91 (unrelated)

Result: Return Section A — it is semantically relevant.
```

Read:
- https://supabase.com/docs/guides/database/extensions/pgvector
- https://platform.openai.com/docs/guides/embeddings

### 🛠️ Action Item

1. Go to supabase.com → Create a new project
2. Open the SQL Editor and run:
```sql
-- Enable the vector extension
create extension if not exists vector;

-- Create your laws table
create table indian_laws (
  id bigserial primary key,
  act_name text not null,
  section_number text,
  section_title text,
  content text not null,
  embedding vector(1536),  -- 1536 dimensions for OpenAI embeddings
  created_at timestamp default now()
);

-- Create an index for fast similarity search
create index on indian_laws
using ivfflat (embedding vector_cosine_ops)
with (lists = 100);
```
3. Confirm the table exists in the Table Editor
4. Note down your Supabase URL and anon key — add them to your `.env`

### ✅ Done When
- Table `indian_laws` exists in Supabase
- You can explain: *"Why do we store vectors instead of just doing keyword search?"*

---

## Day 7 — Structure-Aware Legal Chunking (Regex)

### 🧠 What to Learn Today

**Why Normal Chunking Destroys Legal Context**
If you split a law document every 500 words, you might cut in the middle of Section 302. The chunk would have no section number, no act name — just orphaned text. The AI can't cite it properly.

Legal chunking must respect the document's own structure:
- Split at "Section 1", "Section 2" boundaries
- Keep each section's heading + full text together
- Store the Act name and Section number as metadata

**Regular Expressions (Regex)**
A pattern-matching language for text. You define a pattern and Python finds all text matching it.

```python
import re

text = "Section 1. Definitions... Section 2. Penalties..."

# Find all positions where a new Section starts
sections = re.split(r'(Section \d+[\.\-])', text)
# Result: splits at every "Section N." pattern
```

Read:
- https://docs.python.org/3/library/re.html (Focus on: `re.split`, `re.findall`, `re.search`)
- https://regexr.com/ ← Test your patterns here interactively

### 🛠️ Action Item

1. Download a raw text version of the Bharatiya Nyaya Sanhita (BNS) or Indian Penal Code from a government source (indiankanoon.org or legislative.gov.in)
2. Create `ingestion/pipeline.py`
3. Write a function `chunk_legal_document(text: str, act_name: str)` that:
   - Uses `re.split()` to split on section boundaries
   - Returns a list of dictionaries, each containing:
     ```python
     {
       "act_name": "Bharatiya Nyaya Sanhita",
       "section_number": "302",
       "content": "Full text of this section..."
     }
     ```
4. Print the first 5 chunks to verify they are clean and complete

### ✅ Done When
- Function produces clean, complete legal sections
- Each chunk has act_name, section_number, and full content
- No chunk is cut mid-sentence

---

## Day 8 — Generating Embeddings

### 🧠 What to Learn Today

**How Embedding APIs Work**
You send text → The API returns a list of ~1536 numbers → You store those numbers.
That's it. The math happens inside the model. Your job is just to call the API and store the result.

```python
from openai import OpenAI
client = OpenAI(api_key="...")

response = client.embeddings.create(
    model="text-embedding-3-small",
    input="Whoever commits murder shall be punished with death"
)

vector = response.data[0].embedding  # A list of 1536 floats
print(len(vector))  # 1536
```

**Important: Rate Limits**
Embedding APIs have rate limits. If you embed 500 sections in a loop with no delay, you'll get errors. Add a small `await asyncio.sleep(0.1)` between calls.

Read:
- https://platform.openai.com/docs/api-reference/embeddings

### 🛠️ Action Item

Update `ingestion/pipeline.py`:
1. Write an async function `generate_embedding(text: str) -> list[float]`
   - Calls OpenAI's embedding API with model `text-embedding-3-small`
   - Returns the vector (list of floats)
2. Write an async function `embed_all_chunks(chunks: list[dict]) -> list[dict]`
   - Loops through your chunks from Day 7
   - Calls `generate_embedding()` for each chunk's `content`
   - Adds the vector to each chunk dict as `"embedding": [...]`
   - Includes `asyncio.sleep(0.1)` to respect rate limits
3. Test with just 3 chunks first — print the length of the embedding (should be 1536)

### ✅ Done When
- 3 chunks successfully embedded
- Each chunk dict now has an "embedding" key with 1536 numbers
- You can explain: *"Why does the embedding model return exactly 1536 numbers?"*

---

## Day 9 — Storing Embeddings in Supabase

### 🧠 What to Learn Today

**Async Database Drivers**
To talk to PostgreSQL from Python asynchronously, you need a driver. `supabase-py` is the official Python client — it wraps the complexity of database connections.

**SQL Injection — Why Parameterized Queries Matter**
NEVER build SQL strings by concatenating user input:
```python
# DANGEROUS — user could inject malicious SQL
query = f"INSERT INTO laws WHERE content = '{user_input}'"

# SAFE — the driver handles escaping automatically
data = {"content": user_input}
supabase.table("indian_laws").insert(data).execute()
```

Read:
- https://supabase.com/docs/reference/python/introduction
- https://supabase.com/docs/reference/python/insert

### 🛠️ Action Item

Update `ingestion/pipeline.py`:
1. Initialize the Supabase client using your URL and key from `.env`
2. Write a function `store_chunk(chunk: dict)` that:
   - Takes a chunk dict (with embedding already added)
   - Inserts it into the `indian_laws` table using `supabase.table().insert().execute()`
3. Write the full pipeline function `run_ingestion(file_path: str, act_name: str)` that:
   - Reads the text file
   - Chunks it
   - Embeds each chunk
   - Stores each chunk in Supabase
4. Run it on your BNS text file
5. Check your Supabase Table Editor — rows should appear with vectors

### ✅ Done When
- Rows appear in Supabase with text content AND vector data
- You can explain: *"What would happen if we didn't use parameterized queries?"*

---

## Day 10 — The Semantic Search Function

### 🧠 What to Learn Today

**pgvector's Search Operator**
Supabase lets you search for the most similar vectors using a special SQL function:

```sql
SELECT content, act_name, section_number,
       1 - (embedding <=> '[0.23, -0.87, ...]') as similarity
FROM indian_laws
ORDER BY embedding <=> '[0.23, -0.87, ...]'
LIMIT 5;
```

`<=>` = cosine distance operator. Lower distance = more similar.

**The Full Retrieval Flow:**
```
User question (text)
       ↓
Convert to vector using embedding model
       ↓
Run pgvector search against database
       ↓
Return top 5 most relevant law sections
```

Read:
- https://supabase.com/docs/guides/database/extensions/pgvector#querying-a-vector--similarity-search

### 🛠️ Action Item

Create `core/retriever.py`:
1. Write a function `retrieve_relevant_laws(question: str, limit: int = 5) -> list[dict]`
   - Embeds the user's question using your embedding function
   - Calls Supabase's `match_documents` RPC or a raw SQL query using pgvector
   - Returns the top 5 matching law sections as a list of dicts
2. Create a test script — ask it "What is the punishment for robbery?" and print what it finds
3. The returned sections should actually be about robbery or related laws

You will need to create a Supabase RPC (stored function) for vector search. In Supabase SQL Editor, run:
```sql
create or replace function match_laws(
  query_embedding vector(1536),
  match_count int default 5
)
returns table (
  id bigint,
  act_name text,
  section_number text,
  content text,
  similarity float
)
language sql stable
as $$
  select id, act_name, section_number, content,
         1 - (embedding <=> query_embedding) as similarity
  from indian_laws
  order by embedding <=> query_embedding
  limit match_count;
$$;
```

### ✅ Done When
- Search for "punishment for murder" returns Section 302 or equivalent BNS sections
- Results are ranked by relevance (most relevant first)
- You can explain: *"Why do we embed the question before searching? Why not just search text?"*

---

---

# 📅 WEEK 3 — Strict RAG & Zero-Hallucination

**Goal:** Connect the database to the LLM. Force the AI to only use retrieved laws and cite them explicitly.

---

## Day 11 — The RAG Loop (Connecting Everything)

### 🧠 What to Learn Today

**What is RAG?**
Retrieval-Augmented Generation. Three steps:
1. **Retrieve** — Search your database for relevant laws
2. **Augment** — Inject those laws into the LLM's context (system prompt)
3. **Generate** — LLM reads the injected laws and generates a cited answer

Without RAG: LLM uses its training data (possibly outdated or wrong for Indian law).
With RAG: LLM ONLY uses the laws you retrieved from your verified database.

```
System Prompt Structure:
─────────────────────────────────────
You are an Indian Legal Information Assistant.

SOURCE OF TRUTH — RETRIEVED LAWS:
[Section 302, BNS]: "Whoever commits murder..."
[Section 103, BNS]: "The right of private defence..."

RULES:
- Answer ONLY using the SOURCE OF TRUTH above
- Cite every claim with [Section X, ActName]
- If the answer is not in SOURCE OF TRUTH, say "I cannot find this"
─────────────────────────────────────
```

### 🛠️ Action Item

Create `core/orchestrator.py`:
1. Write `format_laws_context(laws: list[dict]) -> str` that formats retrieved laws into a readable string for the system prompt
2. Write `async def rag_stream(question: str)` that:
   - Calls `retrieve_relevant_laws(question)` from your retriever
   - Formats the laws using `format_laws_context()`
   - Injects them into the system prompt under "SOURCE OF TRUTH"
   - Calls your streaming LLM function
   - Yields tokens
3. Update your `/api/chat` endpoint to use `rag_stream()` instead of the basic LLM call

### ✅ Done When
- Ask "What is the punishment for theft?"
- The AI cites "[Section X, BNS]" in its answer
- The answer matches what's actually in your database
- You can explain: *"Why do we inject laws into the system prompt instead of the user message?"*

---

## Day 12 — Strict Citations & Chain-of-Thought Prompting

### 🧠 What to Learn Today

**Chain-of-Thought Prompting**
Telling the LLM to reason step by step before answering produces more accurate and more citable responses.

**Citation Enforcement**
Your system prompt must be explicit and mechanical about citations. Vague instructions produce vague output. Specific instructions produce specific output.

Bad instruction: *"Please cite your sources."*
Good instruction: *"After every sentence that states a legal fact, you MUST write [Section X, Act Name] in square brackets. If you cannot find a section to cite, you cannot state that fact."*

**Temperature = 0**
Setting LLM temperature to 0 (or 0.1) makes responses deterministic and factual. Higher temperatures increase creativity — the opposite of what you want for legal information.

### 🛠️ Action Item

Rewrite your system prompt in `core/llm.py` with these elements:
1. Identity: Indian Legal Information Assistant, not an advisor
2. Source of Truth section: clearly labeled, injected laws go here
3. Citation rule: EVERY legal claim must be followed by [Section X, ActName]
4. Disclaimer rule: End every response with "This is legal information, not legal advice. Consult a qualified advocate for your specific situation."
5. Set `temperature=0` in your Groq/OpenAI API call

Test: Ask 5 different legal questions and verify every answer has citations.

### ✅ Done When
- Every AI response has at least one [Section X, Act] citation
- Every response ends with the disclaimer
- You can explain: *"What does temperature=0 do and why do we use it for legal AI?"*

---

## Day 13 — The "I Don't Know" Fallback (Hallucination Prevention)

### 🧠 What to Learn Today

**The Most Dangerous AI Behavior: Confident Wrongness**
An LLM that says "I'm not sure" is safe. An LLM that confidently states wrong laws is catastrophic for a legal app.

You need TWO layers of protection:
1. **Prompt-level:** System prompt explicitly instructs the AI to say "I cannot find this" when source material doesn't answer the question
2. **Code-level:** Check the similarity score of retrieved laws. If the best match has less than 0.7 similarity, the database doesn't have relevant information — don't even send it to the LLM.

```python
async def rag_stream(question: str):
    laws = await retrieve_relevant_laws(question)

    # Code-level hallucination check
    if not laws or laws[0]["similarity"] < 0.70:
        yield "I cannot find relevant information about this topic "
        yield "in my current legal database. Please consult a qualified "
        yield "advocate or visit indiankanoon.org for more information."
        return  # Stop here — don't call LLM at all

    # Only reach here if we have relevant laws
    context = format_laws_context(laws)
    async for token in stream_llm(question, context):
        yield token
```

### 🛠️ Action Item

1. Update `core/orchestrator.py` with the similarity threshold check (0.70 or adjust based on your testing)
2. Update the system prompt with explicit instructions for the LLM to say "I cannot find this in my current database" when the SOURCE OF TRUTH doesn't answer the question
3. Test with clearly off-topic questions:
   - "What is the recipe for biryani?" → Should get the code-level fallback
   - "Who won the IPL?" → Should get the code-level fallback
   - "What is Section 302?" → Should get a proper cited answer

### ✅ Done When
- Off-topic questions get the fallback message
- On-topic questions get cited answers
- You can explain: *"Why do we need BOTH a code-level check AND a prompt-level instruction?"*

---

## Day 14 — System Testing & Edge Cases

### 🧠 What to Learn Today

No new concepts today. This is your quality day.

**What to test for in a legal AI:**
- Vague questions ("I have a problem with my landlord") → Should ask for more detail or give general tenancy law info
- Questions about laws not in your database → Should trigger fallback
- Questions with multiple applicable laws → Should cite all relevant sections
- Leading questions ("My landlord is definitely wrong, right?") → Should never agree, should present both sides
- Conflicting sections → Should present both and note the conflict

### 🛠️ Action Item

Open Postman/Thunder Client and test 20 different questions:

| Category | Example | Expected Behavior |
|----------|---------|-------------------|
| Direct law question | "What is Section 302 BNS?" | Cited answer |
| Scenario question | "My neighbor hit me, what can I do?" | Relevant sections cited |
| Off-topic | "What is the capital of France?" | Fallback message |
| Fake law | "What does Section 999 say?" | Fallback message |
| Vague | "I have a legal problem" | General information or clarification |
| Leading | "I should win this case right?" | Neutral, no prediction |

Document every test result. Fix any failures. This is real QA engineering — interviewers love when you talk about edge cases you found and fixed.

### ✅ Done When
- All 20 tests behave as expected
- You have a written list of edge cases you found and fixed

---

## Day 15 — The Crisis Router

### 🧠 What to Learn Today

**Fast Classification Before Heavy Processing**
Some legal situations are emergencies: "I am being arrested right now", "Police are at my door." These users need immediate constitutional rights information, not a 3-second database search.

The solution: A fast pre-classification step.
- Send the user's message to the LLM with a simple classification prompt
- If it's a CRISIS, skip the database search and immediately stream pre-written constitutional rights
- If it's normal, run the full RAG pipeline

```python
async def classify_query(question: str) -> str:
    # Small, fast LLM call — just classify
    response = await fast_llm(
        system="Classify the user's message as exactly one of: CRISIS, GENERAL",
        user=question
    )
    return response.strip()  # Returns "CRISIS" or "GENERAL"
```

### 🛠️ Action Item

Create `router/classifier.py`:
1. Write `classify_query(question: str) -> str` — returns "CRISIS" or "GENERAL"
2. Define a `CRISIS_RESPONSE` constant with immediate constitutional rights:
   - Right to be informed of grounds of arrest (Article 22)
   - Right to legal representation
   - Right to be produced before magistrate within 24 hours
   - Right to remain silent
3. Update your `/api/chat` endpoint to:
   - First call `classify_query()`
   - If CRISIS → stream `CRISIS_RESPONSE` immediately (no database call)
   - If GENERAL → run the full RAG pipeline

### ✅ Done When
- "Police are arresting me right now" → Instantly gets constitutional rights
- "What is theft?" → Goes through normal RAG pipeline
- Crisis response appears noticeably faster than normal responses

---

---

# 📅 WEEK 4 — Frontend, Deployment & Polish

**Goal:** Connect your React frontend, deploy everything live, and prepare to talk about it confidently.

---

## Day 16 — Connect React Frontend

### 🧠 What to Learn Today

**CORS — Why Your Browser Blocks Your Own API**
Browsers block requests from one origin (localhost:5173) to another (localhost:8000) unless the server explicitly allows it. This is a security feature. You need to configure CORS in FastAPI.

**EventSource API (Browser SSE)**
The browser has a built-in API for receiving Server-Sent Events. In React:
```javascript
const eventSource = new EventSource('/api/chat');
eventSource.onmessage = (event) => {
    const data = JSON.parse(event.data);
    setMessage(prev => prev + data.token);
};
```

Since you know React, your action today is:
1. Add CORS middleware to FastAPI
2. Build the chat UI component in React
3. Connect EventSource to your streaming endpoint
4. Show streaming text in real time

### 🛠️ Action Item

1. Install CORS middleware: `pip install fastapi[all]`
2. Add to `main.py`:
```python
from fastapi.middleware.cors import CORSMiddleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:5173"],
    allow_methods=["*"],
    allow_headers=["*"],
)
```
3. Build a React chat interface (Vite + Tailwind — you know this already):
   - Input box for the question
   - Submit button
   - Response area that shows streaming text
4. Test the full flow: Type question in React → See answer stream in real time

### ✅ Done When
- Full flow works: React → FastAPI → Supabase → Groq → Streamed back to React UI
- Text appears word by word in the browser

---

## Day 17 — PDF Upload for Laws (Admin Ingestion UI)

### 🧠 What to Learn Today

**File Uploads in FastAPI**
FastAPI handles file uploads with `UploadFile` — a special type that gives you access to the file as a stream without loading it all into memory.

Read:
- https://fastapi.tiangolo.com/tutorial/request-files/

### 🛠️ Action Item

1. Add a new route `POST /api/ingest` to `main.py`:
   - Accepts `UploadFile` (PDF or TXT)
   - Reads the file content
   - Passes content to your `run_ingestion()` pipeline from Day 9
   - Returns `{"status": "success", "chunks_stored": N}`
2. Create a simple admin page in React (just for you — no fancy UI needed):
   - File input that accepts PDF/TXT
   - Upload button that calls `POST /api/ingest`
   - Shows success/error message
3. Test: Upload a new PDF of a law → Immediately ask a question about it → Should get cited answers

### ✅ Done When
- You can upload a new law PDF and immediately query it
- No code changes needed to add new laws — this is your "Dynamic Knowledge Base"

---

## Day 18 — PDF Text Extraction (Contract Analysis)

### 🧠 What to Learn Today

**PDF Extraction Libraries**
PDFs are complex — they store text in visual positions, not logical order. Different libraries handle this differently.

```bash
pip install pdfplumber
```

```python
import pdfplumber

def extract_pdf_text(file_bytes: bytes) -> str:
    with pdfplumber.open(io.BytesIO(file_bytes)) as pdf:
        text = ""
        for page in pdf.pages:
            text += page.extract_text() or ""
    return text
```

### 🛠️ Action Item

Create `tools/pdf_parser.py`:
1. Write `extract_text_from_pdf(file_bytes: bytes) -> str`
2. Add a new route `POST /api/analyze-contract`:
   - Accepts a PDF upload (user's contract/lease/agreement)
   - Extracts text using your parser
   - User also sends a question: "Does this violate labor laws?"
   - Embeds the question → retrieves relevant Indian Contract Act sections
   - Sends BOTH the contract text AND the retrieved laws to the LLM
   - LLM analyzes and streams back flagged clauses with citations
3. Test with a sample rental agreement or employment contract

### ✅ Done When
- Upload a contract → Ask "Is this valid under Indian law?" → Get cited analysis

---

## Day 19 — Deployment on Railway/Render

### 🧠 What to Learn Today

**Production vs Development**
Development: You run `uvicorn main:app --reload` locally.
Production: A cloud server runs your app 24/7 without `--reload`.

**Environment Variables in Production**
Never commit your `.env` file. On Railway/Render, you set environment variables in the dashboard UI — the platform injects them securely.

Read:
- https://railway.app/docs (Railway deployment)
- OR https://render.com/docs/deploy-fastapi (Render deployment)

### 🛠️ Action Item

1. Create `Procfile` (for Railway):
```
web: uvicorn main:app --host 0.0.0.0 --port $PORT
```
2. Ensure `requirements.txt` is complete and accurate
3. Push to GitHub
4. Connect GitHub repo to Railway or Render
5. Set all environment variables in the dashboard (GROQ_API_KEY, SUPABASE_URL, etc.)
6. Deploy and get a live URL
7. Test your live API in Postman

### ✅ Done When
- Your API is live at a public URL
- All endpoints work exactly as they did locally
- You can share the URL with anyone

---

## Day 20 — README, Architecture Diagram & Documentation

### 🧠 What to Learn Today

**The Interview Multiplier**
A good README transforms your project from "code on GitHub" to "a product I built." Interviewers and founders look at README first. It should answer: What is this? Why does it exist? How does it work?

### 🛠️ Action Item

Write a professional `README.md` for your GitHub repo. Include:
1. **Project title and one-line description**
2. **The problem it solves** (legal information inaccessibility in India)
3. **Architecture diagram** (ASCII or image — draw the flow from Day 0's diagram)
4. **Tech stack table** with WHY each technology was chosen
5. **Key engineering decisions** — explain:
   - Why RAG instead of just prompting the LLM
   - Why pgvector instead of a dedicated vector DB like Pinecone
   - Why streaming instead of waiting for full response
   - Why the similarity threshold prevents hallucinations
6. **API documentation** — list your endpoints, request format, response format
7. **Setup instructions** — how to run locally

---

## Day 21 — Interview Preparation & Reflection

### 🧠 What to Practice Today

**The 5 questions you WILL be asked:**

**Q1: "Walk me through how your RAG system works."**
Answer template: "When a user asks a question, instead of sending it directly to the LLM, my system first converts the question into a vector embedding using OpenAI's text-embedding-3-small model. It then queries a pgvector database in Supabase to find the top 5 most semantically similar law sections using cosine similarity. Those sections are injected into the LLM's system prompt under a 'Source of Truth' heading. The LLM is strictly instructed to only use that injected content and cite every claim. This prevents hallucination because the LLM never relies on its training data — it reads actual laws in real time."

**Q2: "Why pgvector instead of Pinecone?"**
Answer: "Pgvector runs inside PostgreSQL, which means I have one database for both relational data (users, sessions) and vector search. This simplifies the architecture, reduces cost, and eliminates a network hop. For the scale of this MVP, pgvector is more than sufficient, and Supabase makes it trivially easy to deploy."

**Q3: "How did you prevent hallucinations?"**
Answer: "Two layers. First, a code-level similarity threshold — if the best retrieved law has cosine similarity below 0.70, the system responds with a fallback message without calling the LLM at all. Second, the system prompt explicitly instructs the LLM to say 'I cannot find this in my database' if the injected laws don't answer the question, and to never state a fact without a [Section X, Act] citation."

**Q4: "What is streaming and why did you implement it?"**
Answer: "Without streaming, users stare at a blank screen for 3-5 seconds while waiting for the complete LLM response. With SSE streaming, text appears word by word from the first token. FastAPI's StreamingResponse keeps the HTTP connection open while the LLM generates tokens. On the frontend, EventSource handles this natively. The result is a ChatGPT-like experience that feels instant."

**Q5: "What would you add next?"**
Answer: "My architecture already accounts for this. The tools/ directory is designed as a plugin registry — I can add a Citation Verifier tool or an Indian Kanoon web searcher by dropping a new .py file with a defined schema, and the orchestrator auto-discovers it on startup. Next, I'd add voice using WebRTC and expand the knowledge base to cover all major Indian acts."

### 🛠️ Action Item

1. Record yourself answering all 5 questions on your phone
2. Watch it back — identify where you pause, stammer, or say "basically"
3. Record again until it sounds natural and confident
4. Write a LinkedIn post about what you built (this alone gets you noticed)

---

---

# 📚 Reference — Concepts to Master

| Concept | Why It Matters | Where to Learn |
|---------|---------------|----------------|
| async/await | Prevents server freezing | Python asyncio docs |
| Pydantic | Data validation | pydantic.dev |
| Vector Embeddings | Core of semantic search | OpenAI embedding docs |
| Cosine Similarity | How vector search works | Wikipedia + pgvector docs |
| RAG Pattern | Zero-hallucination architecture | Any LangChain RAG tutorial |
| SSE Streaming | Real-time text delivery | MDN Web Docs |
| pgvector | SQL vector search | Supabase pgvector guide |
| SQL Basics | Database queries | PostgreSQL tutorial |
| Git | Version control | git-scm.com |
| Regex | Legal document chunking | regexr.com |

---

# 🚫 The Anti-Vibe-Code Rules

Post these somewhere visible while you work:

1. **Never copy-paste code you don't understand.** Type it. If you don't know what a line does, stop and find out before continuing.
2. **Never use Copilot/Cursor autocomplete for logic.** Use it only for boilerplate (imports, variable names).
3. **Break things on purpose.** Remove a random line and predict what will fail. Run it. Were you right?
4. **Explain before you code.** Before writing a function, write a comment in plain English explaining exactly what it does.
5. **Commit daily.** `git commit -m "Day X: built [specific thing]"`. Looking back at this log will show you how far you've come.

---

# 📊 Progress Tracker

| Day | Topic | Status | Journal Written? |
|-----|-------|--------|-----------------|
| 1 | Environment & Async | ⬜ | ⬜ |
| 2 | FastAPI & Pydantic | ⬜ | ⬜ |
| 3 | System Prompt & LLM | ⬜ | ⬜ |
| 4 | Generators & yield | ⬜ | ⬜ |
| 5 | SSE Streaming | ⬜ | ⬜ |
| 6 | Vector DB Setup | ⬜ | ⬜ |
| 7 | Legal Chunking | ⬜ | ⬜ |
| 8 | Embeddings | ⬜ | ⬜ |
| 9 | Storing in Supabase | ⬜ | ⬜ |
| 10 | Semantic Search | ⬜ | ⬜ |
| 11 | RAG Loop | ⬜ | ⬜ |
| 12 | Strict Citations | ⬜ | ⬜ |
| 13 | Hallucination Prevention | ⬜ | ⬜ |
| 14 | System Testing | ⬜ | ⬜ |
| 15 | Crisis Router | ⬜ | ⬜ |
| 16 | React Frontend | ⬜ | ⬜ |
| 17 | PDF Ingestion UI | ⬜ | ⬜ |
| 18 | Contract Analysis | ⬜ | ⬜ |
| 19 | Deployment | ⬜ | ⬜ |
| 20 | Documentation | ⬜ | ⬜ |
| 21 | Interview Prep | ⬜ | ⬜ |

---

*Built for your AI Personal Lawyer project — India MVP*
*Version 1.0 | Follow this guide day by day, concept by concept.*
*The goal is not to finish fast. The goal is to understand deeply.*