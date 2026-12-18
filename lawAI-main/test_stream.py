import asyncio
from core.llm import stream_llm

async def main():
    try:
        print("Starting stream...")
        async for chunk in stream_llm("test question"):
            print(chunk, end="", flush=True)
        print("\nDone")
    except Exception as e:
        print(f"\nError: {type(e).__name__}: {e}")

if __name__ == "__main__":
    asyncio.run(main())
