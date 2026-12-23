import sys
import time
import serial
from google import genai
from google.genai import types

API_KEY = "YOUR_API_KEY_HERE"
PORT = sys.argv[1] if len(sys.argv) > 1 else "COM1"

MODEL_FALLBACKS = [
    sys.argv[2] if len(sys.argv) > 2 else "gemini-3.6-flash",
    "gemini-3.5-flash",
    "gemini-3.5-flash-lite",
]

SYSTEM_INSTRUCTION = (
    "You are chatting over a 1980s DOS serial terminal. "
    "Reply like a sharp, slightly sarcastic 1980s teenager. "
    "Keep replies to 1-2 short sentences using only standard "
    "printable ASCII characters, no markdown, no symbols."
)


def sanitize_for_dos(text: str) -> str:
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    out = []
    for ch in text:
        if ch == "\n":
            out.append("\r")
        elif 32 <= ord(ch) <= 126:
            out.append(ch)
    return "".join(out)


def send_paced(
    ser: serial.Serial, payload: str, chunk_size: int = 16, delay: float = 0.015
) -> None:
    raw = payload.encode("ascii", errors="ignore")
    for i in range(0, len(raw), chunk_size):
        ser.write(raw[i : i + chunk_size])
        ser.flush()
        time.sleep(delay)


def is_retryable_error(exc: Exception) -> bool:
    msg = str(exc).upper()
    return any(
        token in msg
        for token in (
            "503",
            "UNAVAILABLE",
            "429",
            "RESOURCE_EXHAUSTED",
            "DEADLINE_EXCEEDED",
            "500",
            "INTERNAL",
        )
    )


def send_with_fallback(
    client: genai.Client,
    config: types.GenerateContentConfig,
    models: list[str],
    history: list[types.Content],
    prompt: str,
) -> tuple[str, list[str]]:
    """Send prompt using the first available model in `models`, stepping down on 503/errors."""
    last_exc: Exception | None = None
    active_models = list(models)

    for idx, model_id in enumerate(active_models):
        for attempt in range(2):
            try:
                chat = client.chats.create(
                    model=model_id,
                    config=config,
                    history=history,
                )
                resp = chat.send_message(prompt, config=config)
                reply = (resp.text or "whatever.").strip()

                if resp.candidates:
                    reason = resp.candidates[0].finish_reason
                    if reason and str(reason).upper() not in ("STOP", "1"):
                        print(f"[WARN] finish_reason={reason}")

                # Keep local history synced for seamless fallback on future turns
                history.append(
                    types.Content(
                        role="user",
                        parts=[types.Part.from_text(text=prompt)],
                    )
                )
                history.append(
                    types.Content(
                        role="model",
                        parts=[types.Part.from_text(text=reply)],
                    )
                )

                if idx > 0:
                    print(f"[MODEL] Fell back to {model_id}")
                return reply, active_models[idx:]
            except Exception as exc:
                last_exc = exc
                print(f"[ERR] {model_id} (attempt {attempt + 1}): {exc}")
                if not is_retryable_error(exc):
                    break
                if attempt == 0:
                    time.sleep(1.0)

        if idx + 1 < len(active_models):
            print(f"[SWITCH] {model_id} -> {active_models[idx + 1]}")

    return f"ugh, api glitch: {last_exc}", active_models


def main() -> None:
    client = genai.Client(api_key=API_KEY)
    config = types.GenerateContentConfig(
        system_instruction=SYSTEM_INSTRUCTION,
        max_output_tokens=512,
        temperature=0.9,
    )
    models = list(MODEL_FALLBACKS)
    history: list[types.Content] = []

    print(
        f"Bridge listening on {PORT} (9600,N,8,1) -> primary {models[0]} "
        f"(fallbacks: {', '.join(models[1:])}) (Ctrl+C to quit)"
    )
    buf = bytearray()

    with serial.Serial(
        PORT, baudrate=9600, bytesize=8, parity="N", stopbits=1, timeout=0.1
    ) as ser:
        while True:
            data = ser.read(256)
            if not data:
                continue

            for b in data:
                if b in (13, 10):
                    prompt = buf.decode("ascii", errors="ignore").strip()
                    buf.clear()
                    if not prompt:
                        continue

                    print(f"[T5200] {prompt}")
                    reply, models = send_with_fallback(
                        client, config, models, history, prompt
                    )
                    print(f"[GEMINI] {reply}")
                    dos_reply = sanitize_for_dos(reply) + "\r"
                    send_paced(ser, dos_reply)
                elif b == 8:
                    if buf:
                        buf.pop()
                elif 32 <= b <= 126:
                    buf.append(b)


if __name__ == "__main__":
    main()
