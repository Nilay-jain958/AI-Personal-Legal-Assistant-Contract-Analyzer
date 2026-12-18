import io
import pdfplumber

def extract_text_from_pdf(file_bytes: bytes) -> str:
    """Extracts raw text from a PDF file using pdfplumber."""
    try:
        with pdfplumber.open(io.BytesIO(file_bytes)) as pdf:
            text = ""
            for page in pdf.pages:
                extracted = page.extract_text()
                if extracted:
                    text += extracted + "\n"
        return text.strip()
    except Exception as e:
        print(f"Failed to parse PDF: {e}")
        return ""
