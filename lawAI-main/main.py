import json
import asyncio
from fastapi import FastAPI, UploadFile, File, Form
from fastapi.responses import StreamingResponse
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

from core.orchestrator import rag_stream, format_laws_context
from core.llm import stream_llm
from core.retriever import retrieve_relevant_laws
from router.classifier import classify_query, CRISIS_RESPONSE, OUT_OF_DOMAIN_RESPONSE
from ingestion.pipeline import run_ingestion, supabase
from tools.pdf_parser import extract_text_from_pdf

app = FastAPI()

# Add CORS Middleware (Day 16)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"], # In a real app, restrict this to your frontend URL
    allow_methods=["*"],
    allow_headers=["*"],
)

class MessageInput(BaseModel):
    role: str
    content: str

class LegalQuery(BaseModel):
    user_id: str
    region: str
    question: str
    history: list[MessageInput] = []

@app.get("/")
async def root():
    return {"Ping": "Welcome to the Law AI API"}

@app.post("/legal-query")
async def handle_legal_query(query: LegalQuery, stream: bool = True):
    if not stream:
        # Non-streaming direct response
        classification = await classify_query(query.question)
        if classification == "CRISIS":
            return {"answer": CRISIS_RESPONSE}
        elif classification == "OUT_OF_DOMAIN":
            return {"answer": OUT_OF_DOMAIN_RESPONSE}
        elif classification == "GENERAL_CHAT":
            full_response = ""
            history_dict = [{"role": msg.role, "content": msg.content} for msg in query.history]
            async for chunk in stream_llm(query.question, mode="general", history=history_dict):
                full_response += chunk
            return {"answer": full_response}

        full_response = ""
        history_dict = [{"role": msg.role, "content": msg.content} for msg in query.history]
        async for chunk in rag_stream(query.question, history=history_dict):
            full_response += chunk
        return {"answer": full_response}

    # Streaming response (SSE)
    async def sse_format():
        # Yield an immediate empty string to force Starlette to flush headers
        # This prevents the frontend from hanging while the AI classifies the query
        yield f"data: {json.dumps({'text': ''})}\n\n"
        
        # Crisis and Domain Router
        classification = await classify_query(query.question)
        if classification == "CRISIS":
            words = CRISIS_RESPONSE.split()
            for word in words:
                data = json.dumps({"text": word + " "})
                yield f"data: {data}\n\n"
                await asyncio.sleep(0.05) # simulate streaming
            return
            
        if classification == "OUT_OF_DOMAIN":
            words = OUT_OF_DOMAIN_RESPONSE.split()
            for word in words:
                data = json.dumps({"text": word + " "})
                yield f"data: {data}\n\n"
                await asyncio.sleep(0.02) # simulate streaming
            return
        
        # General Conversation Route
        if classification == "GENERAL_CHAT":
            history_dict = [{"role": msg.role, "content": msg.content} for msg in query.history]
            async for chunk in stream_llm(query.question, mode="general", history=history_dict):
                data = json.dumps({"text": chunk})
                yield f"data: {data}\n\n"
            return

        # Day 11-13: Strict RAG Stream
        history_dict = [{"role": msg.role, "content": msg.content} for msg in query.history]
        async for chunk in rag_stream(query.question, history=history_dict):
            data = json.dumps({"text": chunk})
            yield f"data: {data}\n\n"
            
    return StreamingResponse(sse_format(), media_type="text/event-stream")

@app.post("/api/ingest")
async def ingest_document(file: UploadFile = File(...), act_name: str = Form(...)):
    """Day 17: Upload new laws to the vector database dynamically"""
    try:
        content = await file.read()
        
        if file.filename and file.filename.lower().endswith(".pdf"):
            text = extract_text_from_pdf(content)
            if not text:
                return {"status": "error", "message": "Failed to extract text from PDF"}
        else:
            text = content.decode("utf-8")
            
        result = await run_ingestion(text, act_name)
        return {"status": "success", "chunks_stored": result["chunks_stored"]}
    except Exception as e:
        return {"status": "error", "message": str(e)}

@app.get("/api/laws")
async def get_laws():
    """Fetch the latest 50 indexed laws for the admin panel"""
    if not supabase:
        return {"status": "error", "message": "Supabase not configured"}
    try:
        data = supabase.table("indian_laws").select("id, act_name, section_number, content").order("id", desc=True).limit(50).execute()
        return {"status": "success", "laws": data.data}
    except Exception as e:
        return {"status": "error", "message": str(e)}

@app.delete("/api/laws/{law_id}")
async def delete_law(law_id: str):
    """Delete a specific chunk"""
    if not supabase:
        return {"status": "error", "message": "Supabase not configured"}
    try:
        supabase.table("indian_laws").delete().eq("id", law_id).execute()
        return {"status": "success"}
    except Exception as e:
        return {"status": "error", "message": str(e)}

@app.delete("/api/laws/act/{act_name}")
async def delete_act(act_name: str):
    """Delete all chunks for a specific act"""
    if not supabase:
        return {"status": "error", "message": "Supabase not configured"}
    try:
        supabase.table("indian_laws").delete().eq("act_name", act_name).execute()
        return {"status": "success"}
    except Exception as e:
        return {"status": "error", "message": str(e)}

@app.post("/api/analyze-contract")
async def analyze_contract(file: UploadFile = File(...), question: str = Form(...)):
    """Day 18: Analyze user uploaded PDF contracts against Indian Law"""
    try:
        content = await file.read()
        contract_text = extract_text_from_pdf(content)
        
        if not contract_text:
            return {"status": "error", "message": "Failed to extract text from PDF"}
        
        async def sse_format():
            # Find relevant laws for the user's question
            laws = await retrieve_relevant_laws(question)
            laws_context = format_laws_context(laws)
            
            # Combine contract text + laws as the context
            full_context = (
                f"{laws_context}\n\n"
                f"--- USER CONTRACT ---\n"
                f"{contract_text}"
            )
            
            # Analyze using stream_llm (which now accepts context)
            async for chunk in stream_llm(question, full_context):
                data = json.dumps({"text": chunk})
                yield f"data: {data}\n\n"

        return StreamingResponse(sse_format(), media_type="text/event-stream")
    except Exception as e:
        return {"status": "error", "message": str(e)}
