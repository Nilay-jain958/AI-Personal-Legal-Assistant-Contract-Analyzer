import numpy as np
from sentence_transformers import SentenceTransformer

# 1. Load the same embedding model used in your project
print("Loading model 'all-mpnet-base-v2'...")
model = SentenceTransformer('all-mpnet-base-v2')
print("Model loaded!\n")

# 2. Define a few sample legal sections (from our database)
sections = [
    {
        "section_number": "302",
        "act_name": "Bharatiya Nyaya Sanhita",
        "content": "Punishment for murder. Whoever commits murder shall be punished with death or imprisonment for life, and shall also be liable to fine."
    },
    {
        "section_number": "303",
        "act_name": "Bharatiya Nyaya Sanhita",
        "content": "Punishment for murder by life-convict. Whoever, being under sentence of imprisonment for life, commits murder, shall be punished with death."
    },
    {
        "section_number": "378",
        "act_name": "Indian Penal Code",
        "content": "Theft. Whoever, intending to take dishonestly any moveable property out of the possession of any person without that person's consent, moves that property, is said to commit theft."
    }
]

# 3. Embed the sections (convert text into lists of numbers)
print("Converting sections to vectors...")
section_embeddings = []
for sec in sections:
    # model.encode converts text to a 768-dimensional vector (numpy array)
    vector = model.encode(sec["content"])
    sec["vector"] = vector
    print(f"Section {sec['section_number']} Vector (first 5 numbers): {vector[:5]}... (Total length: {len(vector)})")
print()

# 4. Get a user question and convert it to a vector
user_question = "What is the penalty if someone kills another person?"
print(f"User Question: '{user_question}'")
print("Converting user question to vector...")
question_vector = model.encode(user_question)
print(f"Question Vector (first 5 numbers): {question_vector[:5]}...\n")

# 5. Define Cosine Similarity calculation
def cosine_similarity(v1, v2):
    # Cosine similarity measures the angle between two vectors.
    # 1.0 means identical direction (extremely similar conceptually)
    # 0.0 means orthogonal (no relationship)
    dot_product = np.dot(v1, v2)
    norm_v1 = np.linalg.norm(v1)
    norm_v2 = np.linalg.norm(v2)
    return dot_product / (norm_v1 * norm_v2)

# 6. Compare the user question vector against all section vectors
print("Comparing similarity scores:")
print("-" * 60)
for sec in sections:
    score = cosine_similarity(question_vector, sec["vector"])
    print(f"Section {sec['section_number']} ({sec['content'][:30]}...): Similarity Score = {score:.4f}")
print("-" * 60)

print("\nConclusion:")
print("Notice how 'Section 302' (punishment for murder) has the highest similarity score")
print("because 'kills another person' is conceptually closest to 'commits murder',")
print("even though they use completely different words!")
