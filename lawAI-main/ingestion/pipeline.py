import re
import os
import asyncio
from dotenv import load_dotenv
import httpx
from supabase import create_client, Client

load_dotenv()

# Initialize Supabase
url = os.environ.get("SUPABASE_URL")
key = os.environ.get("SUPABASE_KEY")
if url and key:
    supabase: Client = create_client(url, key)
else:
    print("Warning: SUPABASE_URL or SUPABASE_KEY is missing from .env")
    supabase = None

# Lazy local model loader (only loaded if HF_TOKEN is not set)
_local_model = None

def _get_local_model():
    global _local_model
    if _local_model is None:
        try:
            from sentence_transformers import SentenceTransformer
            print("Loading local embedding model (all-mpnet-base-v2)...")
            _local_model = SentenceTransformer('all-mpnet-base-v2')
            print("Model loaded successfully!")
        except Exception as e:
            print(f"Notice: Local sentence_transformers not available ({e}). Using Cloud Inference.")
            return None
    return _local_model

def chunk_legal_document(text: str, act_name: str):
    # We add a leading newline to ensure the very first section matches the regex
    text = "\n" + text.strip()
    
    parts = re.split(r'\n(\d+)\.\s+', text)
    chunks = []
    
    for i in range(1, len(parts) - 1, 2):
        section_number = parts[i]
        content = f"{section_number}. {parts[i+1].strip()}"
        chunks.append({
            "act_name": act_name,
            "section_number": section_number,
            "content": content
        })
        
    return chunks

async def generate_embedding(text: str) -> list[float]:
    hf_token = os.environ.get("HF_TOKEN")
    if hf_token:
        # Use Hugging Face Cloud Inference API (uses almost 0 MB RAM on Render)
        endpoints = [
            "https://router.huggingface.co/hf-inference/models/sentence-transformers/all-mpnet-base-v2",
            "https://api-inference.huggingface.co/pipeline/feature-extraction/sentence-transformers/all-mpnet-base-v2",
        ]
        headers = {"Authorization": f"Bearer {hf_token}"}
        async with httpx.AsyncClient(timeout=30.0) as client:
            for endpoint in endpoints:
                try:
                    response = await client.post(endpoint, headers=headers, json={"inputs": text})
                    if response.status_code == 200:
                        res = response.json()
                        if isinstance(res, list):
                            if len(res) > 0 and isinstance(res[0], list):
                                return res[0]
                            return res
                except Exception as ex:
                    print(f"HF inference notice on {endpoint}: {ex}")
                    continue

    # Fallback to local model if HF_TOKEN is not set or fails
    local_m = _get_local_model()
    if local_m:
        embedding = await asyncio.to_thread(local_m.encode, text)
        return embedding.tolist()
        
    raise RuntimeError("No embedding provider available. Set HF_TOKEN or install sentence-transformers.")

async def store_chunk(chunk: dict):
    # Insert chunk with embedding into Supabase
    if supabase is None:
        raise ValueError("Supabase client not initialized")
    data = supabase.table("indian_laws").insert(chunk).execute()
    return data

async def embed_all_chunks(chunks: list[dict]):
    print(f"Embedding and storing {len(chunks)} chunks...")
    for chunk in chunks:
        print(f"Embedding Section {chunk['section_number']}...")
        # Generate embedding
        embedding = await generate_embedding(chunk["content"])
        chunk["embedding"] = embedding
        
        # Store in DB
        await store_chunk(chunk)
        
    print("Done embedding and storing all chunks.")

async def run_ingestion(text: str, act_name: str):
    chunks = chunk_legal_document(text, act_name)
    await embed_all_chunks(chunks)
    return {"status": "success", "chunks_stored": len(chunks)}

if __name__ == "__main__":
    # Test script to ingest the BNS sample
    async def main():
        base_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        sample_path = os.path.join(base_dir, "bns_sample.txt")
        
        with open(sample_path, "r", encoding="utf-8") as f:
            raw_text = f.read()
            
        await run_ingestion(raw_text, "Bharatiya Nyaya Sanhita")
        
    asyncio.run(main())
