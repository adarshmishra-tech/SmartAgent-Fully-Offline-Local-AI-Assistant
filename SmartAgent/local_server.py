# local_server.py – Fixed for Accelerate + Pipeline conflict (2026-ready)
# Model: microsoft/Phi-3.5-mini-instruct – strong small instruct model

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from transformers import AutoTokenizer, AutoModelForCausalLM, pipeline
import torch
import uvicorn

app = FastAPI(title="SmartAgent Brain • Phi-3.5-mini-instruct")

# Model ID
MODEL_ID = "microsoft/Phi-3.5-mini-instruct"

print(f"Loading {MODEL_ID} ... (first run downloads ~7–8 GB)")

try:
    tokenizer = AutoTokenizer.from_pretrained(MODEL_ID, trust_remote_code=True)

    # Load model with accelerate handling (device_map="auto" spreads layers if GPU available)
    model = AutoModelForCausalLM.from_pretrained(
        MODEL_ID,
        torch_dtype=torch.float16 if torch.cuda.is_available() else torch.float32,
        device_map="auto",                  # This is key – let accelerate decide
        trust_remote_code=True,
        low_cpu_mem_usage=True
    )

    # Create pipeline WITHOUT device= argument (accelerate already placed the model)
    generator = pipeline(
        "text-generation",
        model=model,
        tokenizer=tokenizer,
        # No device= here – removes the conflict
        # Optional: add torch_dtype if you want to force it, but usually not needed
    )

    print("Model loaded successfully!")

except Exception as e:
    raise RuntimeError(
        f"Model load failed: {e}\n"
        "Common fixes:\n"
        "1. pip install --upgrade transformers accelerate torch\n"
        "2. If on CPU only: remove device_map=\"auto\" and try device_map=None\n"
        "3. Check torch cuda: print(torch.cuda.is_available())\n"
    )

# Short-term conversation memory
conversation_history = []

class ChatRequest(BaseModel):
    prompt: str
    max_tokens: int = 220

@app.post("/chat")
def chat(request: ChatRequest):
    global conversation_history

    try:
        # Build prompt with history (Phi-3.5 chat format)
        chat_prompt = ""
        for msg in conversation_history[-6:]:  # keep last 6 turns
            if msg["role"] == "user":
                chat_prompt += f"<|user|>\n{msg['content']}<|end|>\n"
            else:
                chat_prompt += f"<|assistant|>\n{msg['content']}<|end|>\n"

        chat_prompt += f"<|user|>\n{request.prompt}<|end|>\n<|assistant|>"

        # Generate
        outputs = generator(
            chat_prompt,
            max_new_tokens=request.max_tokens,
            do_sample=True,
            temperature=0.65,
            top_p=0.92,
            repetition_penalty=1.12,
            num_return_sequences=1
        )

        response_text = outputs[0]["generated_text"]
        # Extract only the new assistant part
        response = response_text.split("<|assistant|>")[-1].strip()
        if "<|end|>" in response:
            response = response.split("<|end|>")[0].strip()

        # Update history
        conversation_history.append({"role": "user", "content": request.prompt})
        conversation_history.append({"role": "assistant", "content": response})

        return {"response": response}

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8000, log_level="info")