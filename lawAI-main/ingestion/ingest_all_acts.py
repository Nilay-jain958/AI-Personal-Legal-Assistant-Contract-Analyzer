"""
Automated Batch Ingestion Script for Bare Acts
----------------------------------------------
Scans all PDF files in the acts/ directory, extracts titles and sections,
generates embeddings using SentenceTransformers (or HF Inference API),
and inserts them into the Supabase 'indian_laws' table with a progress bar.

Usage:
    python ingestion/ingest_all_acts.py                  # Process all acts
    python ingestion/ingest_all_acts.py --limit 5        # Test first 5 acts
    python ingestion/ingest_all_acts.py --filter "Air"   # Ingest matching act
    python ingestion/ingest_all_acts.py --dry-run        # Test parsing without DB insert
"""

import os
import sys
import re
import glob
import time
import argparse
from typing import List, Dict, Optional

# Ensure UTF-8 output on Windows consoles
if sys.platform == "win32":
    try:
        sys.stdout.reconfigure(encoding='utf-8', errors='replace')
        sys.stderr.reconfigure(encoding='utf-8', errors='replace')
    except Exception:
        pass

from dotenv import load_dotenv
from tqdm import tqdm
import pdfplumber

# Load environment variables
load_dotenv()

# Initialize Supabase client
supabase = None
url = os.environ.get("SUPABASE_URL")
key = os.environ.get("SUPABASE_KEY")

def get_supabase_client():
    global supabase
    if supabase is not None:
        return supabase
    if not url or not key:
        print("[!] Warning: SUPABASE_URL or SUPABASE_KEY missing in .env")
        return None
    try:
        from supabase import create_client
        client = create_client(url, key)
        # Test connection with a fast lightweight check
        client.table("indian_laws").select("id").limit(1).execute()
        supabase = client
        print("[*] Successfully connected to Supabase ('indian_laws' table verified)!\n")
        return supabase
    except Exception as e:
        err_msg = str(e)
        print("\n" + "!" * 70)
        print("[!] Could not connect to Supabase database.")
        if "getaddrinfo" in err_msg or "ConnectError" in err_msg or "Non-existent domain" in err_msg:
            # Extract project ref from URL if possible
            proj_ref = "gihnadsuegnpwvkwvatd"
            if url and "supabase.co" in url:
                try:
                    proj_ref = url.replace("https://", "").split(".")[0]
                except Exception:
                    pass
            print("    Reason: Project host cannot be reached (DNS resolution failed).")
            print("    NOTE: Supabase free-tier automatically pauses projects after 7 days of inactivity.")
            print("    To restore your database:")
            print(f"      1. Open https://supabase.com/dashboard/project/{proj_ref}")
            print("      2. Click 'Restore Project' / 'Resume'.")
            print("      3. Wait 1-2 minutes, then rerun this script!")
        else:
            print(f"    Details: {e}")
        print("!" * 70 + "\n")
        return None

# Embedding Model Handler
_local_model = None

def get_embedding_model():
    """Loads SentenceTransformer locally if available (much faster for batch ingestion)."""
    global _local_model
    if _local_model is not None:
        return _local_model
    try:
        import torch
        # Tune CPU thread pool for optimal laptop performance
        torch.set_num_threads(min(4, os.cpu_count() or 4))
        from sentence_transformers import SentenceTransformer
        print("[*] Loading local embedding model 'sentence-transformers/all-mpnet-base-v2'...")
        _local_model = SentenceTransformer('all-mpnet-base-v2')
        print("[*] Model loaded successfully into memory!\n")
        return _local_model
    except Exception as e:
        print(f"[i] Local sentence-transformers not loaded ({e}). Will use HF Cloud API if token is set.")
        return None

def generate_embeddings_batch(texts: List[str]) -> List[List[float]]:
    """Generates 768-dimensional embeddings for a batch of texts."""
    model = get_embedding_model()
    if model is not None:
        # Encode via local model (batch_size=64 for high throughput)
        vectors = model.encode(texts, batch_size=64, show_progress_bar=False)
        return [v.tolist() for v in vectors]

    # Fallback to HF Cloud API
    import httpx
    hf_token = os.environ.get("HF_TOKEN")
    if not hf_token:
        raise RuntimeError("No embedding model available: please set HF_TOKEN or install sentence-transformers.")

    endpoints = [
        "https://router.huggingface.co/hf-inference/models/sentence-transformers/all-mpnet-base-v2",
        "https://api-inference.huggingface.co/pipeline/feature-extraction/sentence-transformers/all-mpnet-base-v2",
    ]
    headers = {"Authorization": f"Bearer {hf_token}"}
    embeddings = []
    with httpx.Client(timeout=45.0) as client:
        for text in texts:
            success = False
            for endpoint in endpoints:
                try:
                    res = client.post(endpoint, headers=headers, json={"inputs": text})
                    if res.status_code == 200:
                        data = res.json()
                        if isinstance(data, list):
                            if len(data) > 0 and isinstance(data[0], list):
                                embeddings.append(data[0])
                            else:
                                embeddings.append(data)
                            success = True
                            break
                    elif res.status_code == 429:
                        time.sleep(2)
                except Exception:
                    continue
            if not success:
                raise RuntimeError("Failed to generate embedding via Hugging Face API.")
    return embeddings

def clean_act_name_from_filename(filename: str) -> str:
    """Cleans raw PDF filenames into clean Act titles."""
    name = os.path.basename(filename)
    # Strip .pdf extension
    name = re.sub(r'\.pdf$', '', name, flags=re.IGNORECASE)
    # Strip leading digits, periods, quotes (e.g. 'THE ... or 1THE ... or 2. The ...)
    name = re.sub(r'^[\'\"]+', '', name)
    name = re.sub(r'^\d+[\.\s]*', '', name)
    name = re.sub(r'^[^\w]+', '', name)
    # Remove metadata suffixes like (SINGLE DOCUMENT), (Rep., ...), etc.
    name = re.sub(r'\(SINGLE DOCUMENT\)', '', name, flags=re.IGNORECASE)
    name = re.sub(r'\(Rep\..*?\)', '', name, flags=re.IGNORECASE)
    name = re.sub(r'\(Amending.*?\)', '', name, flags=re.IGNORECASE)
    # Normalize whitespaces
    name = re.sub(r'\s+', ' ', name).strip()
    return name

def extract_title_and_text_from_pdf(pdf_path: str):
    """
    Extracts total text and attempts to detect the official Act title from Page 1.
    Returns (act_title, full_text).
    """
    cleaned_filename_title = clean_act_name_from_filename(pdf_path)
    full_text_pages = []

    try:
        import pypdf
        reader = pypdf.PdfReader(pdf_path)
        for page in reader.pages:
            page_text = page.extract_text()
            if page_text:
                full_text_pages.append(page_text)
    except Exception:
        try:
            with pdfplumber.open(pdf_path) as pdf:
                if not pdf.pages:
                    return cleaned_filename_title, ""
                for page in pdf.pages:
                    page_text = page.extract_text()
                    if page_text:
                        full_text_pages.append(page_text)
        except Exception as e:
            print(f"[!] Error opening PDF {os.path.basename(pdf_path)}: {e}")
            return cleaned_filename_title, ""

    if not full_text_pages:
        return cleaned_filename_title, ""

    full_text = "\n".join(full_text_pages)

    # Clean out vertical watermark artifacts like "C\n a\n i\n d\n n\n I"
    full_text = re.sub(r'\n[Cc]\s*\n[Aa]\s*\n[Ii]\s*\n[Dd]\s*\n[Nn]\s*\n[Ii]\b', '', full_text)

    # Try extracting official title from first page
    page1 = full_text_pages[0]
    match = re.search(
        r'\b(THE\s+[A-Z0-9\s,\–\-\(\)]{3,}(?:ACT|CODE|REGULATION|SANHITA|ORDINANCE)[A-Z0-9\s,\–\-\(\)]*,\s*(?:18|19|20)\d{2})',
        page1
    )
    if match:
        extracted_title = re.sub(r'\s+', ' ', match.group(1)).strip()
        # Prefer extracted title if it's clean and under 150 chars
        if 10 < len(extracted_title) < 150:
            return extracted_title, full_text

    return cleaned_filename_title, full_text

def chunk_act_into_sections(full_text: str, act_name: str) -> List[Dict]:
    """
    Intelligently splits full text into numbered sections or semantic chunks.
    Filters out footnotes, arrangement tables, and noise.
    """
    chunks = []
    
    # 1. Skip arrangement of sections if present
    # Usually the main enactment starts after 'BE it enacted' or 'Arrangement of Sections'
    enactment_match = re.search(r'\b(?:BE\s+it\s+enacted|Be\s+it\s+enacted)[^\n]*:', full_text, flags=re.IGNORECASE)
    body_text = full_text[enactment_match.start():] if enactment_match else full_text

    # Pattern for legal sections: newline + Section Number + dot + Section Title / Text
    # Example: '\n1. Short title, extent and commencement' or '\n 43A. Penalty'
    section_pattern = r'\n\s*(\d+[A-Z]?)\.\s+([A-Z][^\n]+)'
    matches = list(re.finditer(section_pattern, body_text))

    # Footnote filter indicators
    footnote_prefixes = (
        'Subs. by', 'Ins. by', 'Ref. by', 'Omitted by', 'The words', 
        'The figures', 'Added by', 'vide notification', 'w.e.f.'
    )

    valid_sections: Dict[str, Dict] = {}

    for i in range(len(matches)):
        sec_num = matches[i].group(1)
        title_line = matches[i].group(2).strip()
        start = matches[i].start()
        end = matches[i + 1].start() if i + 1 < len(matches) else len(body_text)
        content = body_text[start:end].strip()

        # Skip footnotes that look like '1. Subs. by...' or '2. Ins. by...'
        if any(title_line.startswith(prefix) for prefix in footnote_prefixes):
            continue

        # If section already encountered (e.g. in TOC or page header), keep the richer substantive text
        if sec_num not in valid_sections or len(content) > len(valid_sections[sec_num]["content"]):
            # Clean leading section number line
            valid_sections[sec_num] = {
                "act_name": act_name,
                "section_number": sec_num,
                "content": content
            }

    # Sort sections naturally (e.g. 1, 2, 3, 3A, 4...)
    def sort_key(s_str):
        num_part = re.findall(r'\d+', s_str)
        return int(num_part[0]) if num_part else 999999

    sorted_sec_keys = sorted(valid_sections.keys(), key=sort_key)
    for k in sorted_sec_keys:
        sec = valid_sections[k]
        content = sec["content"]
        
        # If a single section is extremely long (> 2500 chars), split into manageable sub-chunks
        if len(content) > 2500:
            paragraphs = content.split("\n\n")
            sub_chunk = ""
            part_idx = 1
            for p in paragraphs:
                if len(sub_chunk) + len(p) < 2000:
                    sub_chunk += "\n\n" + p if sub_chunk else p
                else:
                    chunks.append({
                        "act_name": act_name,
                        "section_number": f"{sec['section_number']} (Part {part_idx})",
                        "content": sub_chunk.strip()
                    })
                    part_idx += 1
                    sub_chunk = p
            if sub_chunk:
                chunks.append({
                    "act_name": act_name,
                    "section_number": f"{sec['section_number']} (Part {part_idx})",
                    "content": sub_chunk.strip()
                })
        else:
            chunks.append(sec)

    # Fallback: If no standard numbered sections matched, use paragraph-window chunking
    if not chunks and len(body_text.strip()) > 100:
        paragraphs = [p.strip() for p in body_text.split("\n\n") if len(p.strip()) > 40]
        window = ""
        chunk_num = 1
        for p in paragraphs:
            if len(window) + len(p) < 1200:
                window += "\n\n" + p if window else p
            else:
                chunks.append({
                    "act_name": act_name,
                    "section_number": f"Part {chunk_num}",
                    "content": window.strip()
                })
                chunk_num += 1
                window = p
        if window:
            chunks.append({
                "act_name": act_name,
                "section_number": f"Part {chunk_num}",
                "content": window.strip()
            })

    return chunks

def is_act_already_ingested(client, act_name: str) -> bool:
    """Checks if any sections of this act already exist in Supabase."""
    if not client:
        return False
    try:
        res = client.table("indian_laws").select("id").eq("act_name", act_name).limit(1).execute()
        return len(res.data) > 0
    except Exception:
        return False

def push_chunks_to_supabase(client, chunks: List[Dict], batch_size: int = 25):
    """Inserts chunks with embeddings in batches to Supabase."""
    if not client:
        raise ValueError("Supabase client is not available.")

    for i in range(0, len(chunks), batch_size):
        batch = chunks[i:i + batch_size]
        client.table("indian_laws").insert(batch).execute()

def main():
    parser = argparse.ArgumentParser(description="Automated Bare Acts Batch Ingestion Pipeline")
    parser.add_argument("--acts-dir", default="acts", help="Directory containing Act PDF files")
    parser.add_argument("--limit", type=int, default=None, help="Process only the first N acts (for testing)")
    parser.add_argument("--filter", type=str, default=None, help="Filter files containing this keyword")
    parser.add_argument("--batch-size", type=int, default=25, help="Batch size for embeddings and DB insert")
    parser.add_argument("--dry-run", action="store_true", help="Parse and embed without pushing to database")
    parser.add_argument("--force", action="store_true", help="Re-ingest even if already in Supabase")
    args = parser.parse_args()

    acts_dir = args.acts_dir
    if not os.path.isabs(acts_dir):
        # Resolve relative to project root
        base_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        acts_dir = os.path.join(base_dir, acts_dir)

    print("=" * 70)
    print(" [LawAI India] Automated Bare Acts Ingestion Engine")
    print("=" * 70)
    print(f"[*] Scanning folder: {acts_dir}")

    all_pdfs = glob.glob(os.path.join(acts_dir, "*.pdf"))
    if not all_pdfs:
        print(f"[!] No PDF files found in {acts_dir}!")
        return

    # Apply filter if provided
    if args.filter:
        all_pdfs = [p for p in all_pdfs if args.filter.lower() in os.path.basename(p).lower()]
        print(f"[*] Applied filter '{args.filter}': found {len(all_pdfs)} matching PDFs.")

    # Apply limit if provided
    if args.limit:
        all_pdfs = all_pdfs[:args.limit]
        print(f"[*] Limiting run to first {len(all_pdfs)} PDFs.")

    print(f"[*] Found {len(all_pdfs)} PDFs queued for processing.\n")

    # Check Supabase connection (unless dry-run)
    db_client = None
    if not args.dry_run:
        db_client = get_supabase_client()
        if not db_client:
            print("[!] Supabase connection not available. Switching to --dry-run mode.")
            args.dry_run = True

    # Pre-load embedding model
    print("[*] Initializing embedding provider...")
    get_embedding_model()

    # Track metrics
    stats = {
        "total_pdfs": len(all_pdfs),
        "ingested_acts": 0,
        "total_sections": 0,
        "skipped_existing": 0,
        "skipped_scanned": 0,
        "errors": 0
    }

    print("\n" + "-" * 70)
    print(" Starting Automated Ingestion...")
    print("-" * 70 + "\n")

    progress_bar = tqdm(all_pdfs, desc="Processing Bare Acts", unit="act", dynamic_ncols=True)

    for pdf_path in progress_bar:
        filename = os.path.basename(pdf_path)
        progress_bar.set_postfix_str(f"Analyzing {filename[:25]}...")

        try:
            cleaned_name = clean_act_name_from_filename(pdf_path)

            # Fast check: skip immediately if already in Supabase before expensive PDF parsing
            if not args.dry_run and not args.force:
                if is_act_already_ingested(db_client, cleaned_name):
                    tqdm.write(f"[-] Skipped '{cleaned_name[:40]}': Already present in Supabase.")
                    stats["skipped_existing"] += 1
                    continue

            # 1. Extract Title & Text
            act_title, full_text = extract_title_and_text_from_pdf(pdf_path)

            if len(full_text.strip()) < 50:
                tqdm.write(f"[~] Skipped '{filename[:35]}': Scanned / No text layer found.")
                stats["skipped_scanned"] += 1
                continue

            # Secondary check if official title extracted from Page 1 differs from cleaned filename
            if not args.dry_run and not args.force and act_title != cleaned_name:
                if is_act_already_ingested(db_client, act_title):
                    tqdm.write(f"[-] Skipped '{act_title[:40]}': Already present in Supabase.")
                    stats["skipped_existing"] += 1
                    continue

            # 2. Chunk into Sections
            chunks = chunk_act_into_sections(full_text, act_title)
            if not chunks:
                tqdm.write(f"[~] Skipped '{act_title[:35]}': Could not extract sections.")
                stats["skipped_scanned"] += 1
                continue

            tqdm.write(f"[*] '{act_title[:35]}': Found {len(chunks)} sections. Ingesting in streaming batches...")

            # 3 & 4. Embed & Upload in Streaming Batches (Immediate visual progress in Supabase!)
            batch_size = args.batch_size
            total_stored = 0

            for b_idx in range(0, len(chunks), batch_size):
                sub_batch = chunks[b_idx : b_idx + batch_size]
                texts_to_embed = [c["content"] for c in sub_batch]
                sub_embeddings = generate_embeddings_batch(texts_to_embed)

                for j, vec in enumerate(sub_embeddings):
                    sub_batch[j]["embedding"] = vec

                if not args.dry_run:
                    push_chunks_to_supabase(db_client, sub_batch, batch_size=batch_size)
                    total_stored += len(sub_batch)
                    tqdm.write(f"    [+] Saved batch: {total_stored}/{len(chunks)} sections in Supabase.")
                else:
                    total_stored += len(sub_batch)
                    tqdm.write(f"    [Dry-Run] Processed: {total_stored}/{len(chunks)} sections.")

            stats["ingested_acts"] += 1
            stats["total_sections"] += len(chunks)

        except Exception as e:
            tqdm.write(f"[!] Error processing {filename}: {e}")
            stats["errors"] += 1

    # Final Summary Report
    print("\n" + "=" * 70)
    print(" [SUMMARY] Ingestion Run Complete! Final Report:")
    print("=" * 70)
    print(f" * Total PDFs Evaluated:        {stats['total_pdfs']}")
    print(f" * Acts Successfully Ingested:  {stats['ingested_acts']}")
    print(f" * Total Legal Sections Stored: {stats['total_sections']}")
    print(f" * Skipped (Already in DB):     {stats['skipped_existing']}")
    print(f" * Skipped (Scanned/Empty PDF): {stats['skipped_scanned']}")
    print(f" * Errors Encountered:          {stats['errors']}")
    print("=" * 70 + "\n")

if __name__ == "__main__":
    main()
