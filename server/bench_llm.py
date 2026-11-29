import os
import time

from dotenv import load_dotenv
from google import genai

load_dotenv()
client = genai.Client(api_key=os.environ["GEMINI_API_KEY"])
model = os.environ["GEMINI_MODEL"]

for i in range(3):
    start = time.time()
    response = client.models.generate_content(model=model, contents="Xin chao")
    usage = response.usage_metadata
    print(
        i + 1,
        round(time.time() - start, 2), "s",
        "| tokens in/out/thinking:",
        usage.prompt_token_count,
        usage.candidates_token_count,
        getattr(usage, "thoughts_token_count", None),
    )
