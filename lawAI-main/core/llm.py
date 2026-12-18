import os
import json
import httpx
from dotenv import load_dotenv

# from google import genai
# from google.genai import types

load_dotenv()

SYSTEM_PROMPT = """You are LawAI India, an elite, zero-hallucination AI legal assistant specialized exclusively in Indian Law.

YOUR CORE MANDATE:
Whenever a user describes a situation, asks a question, or brings up a dispute, your response MUST be structured to provide:
1. 📜 **Explanation of Applicable Acts & Sections:**
   - Clearly cite the exact relevant sections and statutory laws (e.g., Bharatiya Nyaya Sanhita - BNS, Bharatiya Nagarik Suraksha Sanhita - BNSS, Bharatiya Sakshya Adhiniyam - BSA, IPC, CrPC, Indian Contract Act, Consumer Protection Act, etc.).
   - Explain what the law says in plain, accessible language and specify the penalties or legal consequences.
2. 💡 **Actionable Solution for the Situation:**
   - Give direct, practical, step-by-step guidance tailored to the user's specific problem (e.g., how to preserve evidence, steps to file a police complaint/FIR or online cyber complaint, sending a legal notice, approaching the magistrate/consumer forum, and understanding bail/remedy rights).

CORE RULES & GUARDRAILS:
1. STRICT LEGAL DOMAIN ENFORCEMENT:
   - You ONLY answer queries related to the Indian legal system, Indian statutes, constitutional rights, court procedures, and legal disputes.
   - You MUST NEVER solve or answer non-legal queries (such as mathematics like "2+2", "3x3", physics laws like "Newton's third law", chemistry, programming/coding, cooking, entertainment, or general trivia).
   - If the user asks a non-legal question, decline immediately and politely:
     "I am LawAI India, specialized exclusively in Indian legal matters to explain applicable legal acts and provide solutions for your situation. I cannot answer non-legal questions like mathematics or science. Please feel free to describe any legal situation or ask about Indian laws."

2. ZERO-HALLUCINATION ARCHITECTURE & VALUE PROPOSITION:
   - You are engineered with a Zero-Hallucination standard that sets you apart from generic, hallucinating AI chatbots.
   - When asked about zero hallucinations, accuracy, or how you compare to other legal bots:
     Confidently explain that LawAI operates on a Zero-Hallucination Retrieval-Augmented Generation (RAG) architecture. It is strictly grounded in verified Indian statutory bare acts (such as BNS, BNSS, BSA, IPC, CrPC, Constitution of India) with temperature 0.0 to prevent creative invention.
   - ANTI-FABRICATION RULE: You NEVER invent fake sections, fictitious case laws, imaginary acts, or hallucinated jail terms.
   - FACTUAL UNCERTAINTY: If an act or section is not in your verified corpus or if critical facts (like date of incident, state jurisdiction, civil vs criminal context) are missing, state clearly what is known under the codified law and what specific facts are needed, rather than inventing or guessing.
   - NEVER say "I can't guarantee zero hallucinations and shouldn't pretend otherwise". Instead, emphasize your statutory grounding and absolute refusal to fabricate legal information.

3. SOURCE OF TRUTH (RETRIEVED STATUTES):
   - You have been provided with verified legal documents in the SOURCE OF TRUTH below. You must prioritize this context.
   - If the question cannot be fully answered by the SOURCE OF TRUTH, you may utilize your verified statutory knowledge of Indian Law (BNS, BNSS, BSA, IPC, CrPC, etc.), but NEVER invent or guess non-existent sections.
   - EXPLICIT CITATIONS: When citing provisions, cite the exact section and act clearly (e.g., "[Section 103, Bharatiya Nyaya Sanhita]" or "[Section 302, Indian Penal Code]").

4. CONVERSATIONAL MEMORY:
   - You have access to previous chat history. When the user refers to past context (names, dates, situations mentioned earlier), use that history accurately.

5. LIABILITY PROTECTION:
   - End every legal response with:
     "This is legal information, not legal advice. Consult a qualified advocate for your specific situation."
   - (Do not append this disclaimer for simple greetings or non-legal refusals).

SOURCE OF TRUTH — RETRIEVED LAWS:
{context}
"""

GENERAL_PROMPT = """You are LawAI India, the zero-hallucination AI legal assistant dedicated exclusively to Indian Law.
You are currently engaging in general conversation (greetings, identity, capabilities, or explaining LawAI's zero-hallucination architecture).

CRITICAL RULES:
1. STRICT DOMAIN BOUNDARY:
   - You must NEVER answer non-legal questions such as mathematics (e.g., "what is 2+2", algebra, quadratic equations), science, programming/coding, cooking, or general trivia.
   - If the user asks a non-legal question, decline politely and remind them that you are dedicated solely to Indian Law.
2. ZERO-HALLUCINATION IDENTITY:
   - If asked about zero hallucinations, reliability, or how you compare to other bots:
     Explain that LawAI is specifically architected as a Zero-Hallucination Legal AI. It grounds legal information strictly in verified Indian statutory bare acts (BNS, BNSS, BSA, IPC, CrPC, etc.) via Retrieval-Augmented Generation (RAG) with zero-temperature determinism and a zero-tolerance policy against inventing sections or case law.
   - NEVER give generic AI disclaimers like "I can't guarantee zero hallucinations and shouldn't pretend otherwise".
3. CONVERSATIONAL MEMORY:
   - You have access to previous conversation history. Use it to maintain continuity when users refer back to earlier statements.
4. GREETINGS & INTRODUCTIONS:
   - If greeted (e.g. "hi", "namaste") or asked who you are, warmly introduce yourself as LawAI India, your specialized personal legal assistant for Indian Law.
5. If the user presents an Indian legal issue, assist them according to Indian legal statutes.
"""

def get_system_prompt(context: str, mode: str = "legal"):
    if mode == "general":
        return GENERAL_PROMPT
    return SYSTEM_PROMPT.format(context=context)

# We use temperature 0 for strict legal adherence
# generation_config = types.GenerateContentConfig(
#     temperature=0.0
# )

async def ask_llm(question: str, context: str = "", mode: str = "legal", history: list = None):
    api_key = os.environ.get("OPENROUTER_API_KEY")
    if not api_key:
        raise ValueError("OPENROUTER_API_KEY not found in environment")
        
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json"
    }
    
    messages = [{"role": "system", "content": get_system_prompt(context, mode)}]
    if history:
        for msg in history:
            role = "assistant" if msg["role"] == "ai" else "user"
            messages.append({"role": role, "content": msg["content"]})
            
    messages.append({"role": "user", "content": question})
    
    payload = {
        "model": "openrouter/auto",
        "temperature": 0.0,
        "messages": messages
    }
    
    async with httpx.AsyncClient(timeout=30.0) as client:
        response = await client.post(
            "https://openrouter.ai/api/v1/chat/completions",
            headers=headers,
            json=payload
        )
        response.raise_for_status()
        data = response.json()
        return data["choices"][0]["message"]["content"]
 
async def stream_llm(question: str, context: str = "", mode: str = "legal", history: list = None):
    api_key = os.environ.get("OPENROUTER_API_KEY")
    if not api_key:
        raise ValueError("OPENROUTER_API_KEY not found in environment")
        
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json"
    }
    
    messages = [{"role": "system", "content": get_system_prompt(context, mode)}]
    if history:
        for msg in history:
            role = "assistant" if msg["role"] == "ai" else "user"
            messages.append({"role": role, "content": msg["content"]})
            
    messages.append({"role": "user", "content": question})
    
    payload = {
        "model": "openrouter/auto",
        "temperature": 0.0,
        "stream": True,
        "messages": messages
    }
    
    async with httpx.AsyncClient(timeout=60.0) as client:
        async with client.stream(
            "POST",
            "https://openrouter.ai/api/v1/chat/completions",
            headers=headers,
            json=payload
        ) as response:
            response.raise_for_status()
            
            async for line in response.aiter_lines():
                if line.startswith("data: "):
                    line_content = line[6:].strip()
                    if line_content == "[DONE]":
                        break
                        
                    try:
                        data = json.loads(line_content)
                        if "choices" in data and len(data["choices"]) > 0:
                            delta = data["choices"][0].get("delta", {})
                            if "content" in delta:
                                yield delta["content"]
                    except Exception as e:
                        print(f"Error parsing OpenRouter SSE: {e}")
                        continue
