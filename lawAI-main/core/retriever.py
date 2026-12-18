import os
from dotenv import load_dotenv
from supabase import create_client, Client
from ingestion.pipeline import generate_embedding

load_dotenv()

url = os.environ.get("SUPABASE_URL")
key = os.environ.get("SUPABASE_KEY")
if url and key:
    supabase: Client = create_client(url, key)
else:
    supabase = None

async def retrieve_relevant_laws(question: str, limit: int = 5) -> list[dict]:
    if not supabase:
        print("Warning: Supabase client is not initialized.")
        return []
        
    try:
        # Generate embedding for the user's question using pipeline.py's function
        query_embedding = await generate_embedding(question)
        
        # Call the Supabase RPC function (match_laws)
        response = supabase.rpc(
            'match_laws', 
            {'query_embedding': query_embedding, 'match_count': limit}
        ).execute()
        return response.data
    except Exception as e:
        print(f"Error querying Supabase: {e}")
        return []

if __name__ == "__main__":
    import asyncio
    async def test():
        results = await retrieve_relevant_laws("What is the punishment for murder?")
        for res in results:
            print(f"Act: {res['act_name']}, Section: {res['section_number']}")
            print(f"Similarity: {res['similarity']}")
            print("-" * 20)
    
    asyncio.run(test())
