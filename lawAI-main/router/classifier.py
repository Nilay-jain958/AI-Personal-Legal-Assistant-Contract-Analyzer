import os
import re
import json
import httpx
from dotenv import load_dotenv

load_dotenv()

CRISIS_RESPONSE = """
⚠️ **IMMEDIATE LEGAL RIGHTS NOTICE** ⚠️

If you are being arrested, detained, or face immediate police action in India, you have the following constitutional rights:

1. **Right to be informed:** You have the right to know the grounds of your arrest (Article 22).
2. **Right to remain silent:** You do not have to answer questions or sign any confession.
3. **Right to legal representation:** You have the right to consult a lawyer immediately.
4. **Right to be produced before a magistrate:** You must be taken before a magistrate within 24 hours of arrest.

*Do not resist arrest physically. Stay calm, state that you wish to speak to your lawyer, and do not sign anything you do not understand.*
"""

OUT_OF_DOMAIN_RESPONSE = """I am **LawAI India**, a specialized AI assistant dedicated exclusively to **Indian Law**.

My purpose is to **explain applicable legal acts/sections** and provide **actionable solutions for your legal situation**.

I cannot answer non-legal questions (such as mathematics, physics, scientific laws like Newton's laws, coding, entertainment, or general trivia).

⚖️ **How I can assist you:**
• **Act & Section Explanation:** Detailed breakdown of applicable Indian statutes (BNS, IPC, BNSS, CrPC, Contract Act, Consumer Protection Act, IT Act, etc.).
• **Situational Legal Solutions:** Practical steps for your dispute, FIR/police complaints, legal notices, bail rights, or consumer grievances.

*Please describe your legal situation or ask any question regarding Indian Law.*
"""

# Fast local keyword patterns — skip OpenRouter API call for obvious cases (~0ms)
_GENERAL_CHAT_PATTERNS = re.compile(
    r"^\s*(hi|hello|hey|hii|helo|namaste|namaskar|good\s*(morning|afternoon|evening|night)|"
    r"how are you|how r u|what('s| is) up|sup|yo|greetings|"
    r"who are you|what are you|tell me about yourself|what can you do|"
    r"thanks|thank you|thx|ok|okay|bye|goodbye|see you|great|nice|cool|awesome)\W*$",
    re.IGNORECASE,
)

_CRISIS_PATTERNS = re.compile(
    r"\b(arresting|being arrested|police are|police is|they are beating|they are taking|"
    r"detained|detention|custody|lock.?up|help me police|police at my door|raid)\b",
    re.IGNORECASE,
)

_OUT_OF_DOMAIN_PATTERNS = re.compile(
    r"(\b(quadratic equation|pythagoras|derivative|integral|algebra|calculus|trigonometry|geometry|matrix|matrices|logarithm|solve for x)\b|"
    r"\b(newton('s)?\s*(third|second|first|1st|2nd|3rd)?\s*law|law\s+of\s+(gravity|motion|thermodynamics|conservation|reflection|refraction|attraction|cooling)|kepler('s)?\s*law|ohm('s)?\s*law|boyle('s)?\s*law|hooke('s)?\s*law|bernoulli('s)?\s*law|snell('s)?\s*law|physics|chemistry|biology|photosynthesis)\b|"
    r"^\s*(\d+\s*[\+\-\*\/\^\%xX×÷]\s*\d+|what is \d+\s*[\+\-\*\/xX×÷]|calculate\s+\d+|solve\s+\d+|\d+\s*plus\s*\d+|\d+\s*minus\s*\d+|\d+\s*multiplied|\d+\s*divided)|\bwhat is \d+\s*[\+\-\*\/]|\b\d+\s*[\+\-\*\/]\s*\d+\s*=\s*\?|\b\d+\s*[xX*×]\s*\d+\b|"
    r"\b(write a (poem|story|song|essay|joke|code|python|script|program)|how to cook|recipe for|who won the (match|ipl|world cup)|weather in|capital of)\b)",
    re.IGNORECASE,
)

async def classify_query(question: str) -> str:
    """Classifies a user query into 'CRISIS', 'OUT_OF_DOMAIN', 'GENERAL_CHAT', or 'LEGAL_QUERY'.
    Uses fast local patterns first to avoid unnecessary API round-trips."""

    # --- Fast local check (no network, ~0ms) ---
    if _CRISIS_PATTERNS.search(question):
        return "CRISIS"
    if _OUT_OF_DOMAIN_PATTERNS.search(question):
        return "OUT_OF_DOMAIN"
    if _GENERAL_CHAT_PATTERNS.match(question):
        return "GENERAL_CHAT"

    # --- Fallback to OpenRouter for ambiguous queries ---
    api_key = os.environ.get("OPENROUTER_API_KEY")
    if not api_key:
        print("Warning: OPENROUTER_API_KEY not found. Defaulting to LEGAL_QUERY.")
        return "LEGAL_QUERY"
        
    prompt = (
        "You are a router for LawAI India, an AI assistant dedicated exclusively to Indian Law.\n"
        "Classify the following user message as exactly one of: CRISIS, OUT_OF_DOMAIN, GENERAL_CHAT, LEGAL_QUERY\n"
        "- CRISIS: Immediate police action, physical violence, arrest, raid, or urgent detention in India.\n"
        "- OUT_OF_DOMAIN: Any non-legal question such as mathematics (e.g. '2+2', 'quadratic equation', arithmetic, algebra), science, coding, sports, cooking, weather, or non-legal general knowledge.\n"
        "- GENERAL_CHAT: Greetings (e.g. 'hi', 'namaste'), expressions of thanks, questions about who you are, your capabilities, or questions about LawAI's zero-hallucination architecture and reliability.\n"
        "- LEGAL_QUERY: Any question about Indian laws, statutes (IPC, BNS, CrPC, BNSS, CPC, Constitution), rights, court procedures, disputes, contracts, or legal advice.\n"
        "Output ONLY the word CRISIS, OUT_OF_DOMAIN, GENERAL_CHAT, or LEGAL_QUERY."
    )
    
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json"
    }
    
    payload = {
        "model": "openrouter/auto",
        "temperature": 0.0,
        "messages": [
            {"role": "system", "content": prompt},
            {"role": "user", "content": question}
        ]
    }
    
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.post(
                "https://openrouter.ai/api/v1/chat/completions",
                headers=headers,
                json=payload
            )
            response.raise_for_status()
            data = response.json()
            text = data["choices"][0]["message"]["content"].strip().upper()
            
            if "CRISIS" in text:
                return "CRISIS"
            elif "OUT_OF_DOMAIN" in text:
                return "OUT_OF_DOMAIN"
            elif "GENERAL_CHAT" in text:
                return "GENERAL_CHAT"
            return "LEGAL_QUERY"
    except Exception as e:
        print(f"Error classifying query with OpenRouter: {e}")
        return "LEGAL_QUERY"
