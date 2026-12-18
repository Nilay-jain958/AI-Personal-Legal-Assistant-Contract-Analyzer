from core.retriever import retrieve_relevant_laws
from core.llm import stream_llm

def format_laws_context(laws: list[dict]) -> str:
    """Formats retrieved laws into a readable string for the system prompt."""
    if not laws:
        return ""
    
    context_parts = []
    for law in laws:
        # Example format: [Section 302, Bharatiya Nyaya Sanhita]: "Whoever commits murder..."
        context_parts.append(
            f"[{law.get('section_number', 'Unknown Section')}, {law.get('act_name', 'Unknown Act')}]: \"{law.get('content', '')}\""
        )
    return "\n\n".join(context_parts)

async def rag_stream(question: str, history: list = None):
    """Retrieves context and streams the conversational LLM response."""
    laws = await retrieve_relevant_laws(question)
    
    # Only include context if we found highly relevant laws
    if laws and laws[0].get("similarity", 0) >= 0.30:
        context = format_laws_context(laws)
    else:
        context = ""
    
    async for token in stream_llm(question, context, history=history):
        yield token
