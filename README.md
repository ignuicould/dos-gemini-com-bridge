# DOS 6.22 Gemini COM Bridge

Chat with Gemini from an MS-DOS 6.22 / QBasic machine over a null-modem COM cable using a modern host PC as the serial-to-API bridge.

## Repository Layout

```text
dos-gemini-com-bridge/
├── README.md
├── .gitignore
├── requirements.txt
├── bridge/
│   ├── gemini.py
│   └── send_dos.py
└── dos/
    ├── LLMTERM.BAS
    └── RECVFILE.BAS
```

## Files

* `bridge/gemini.py` — Reads ASCII prompts from a COM port at `9600,N,8,1`, maintains chat history with fallback models, sanitizes output to printable ASCII, and paces responses back over serial.
* `bridge/send_dos.py` — Sends a local file to `RECVFILE.BAS` over `COM` at `9600,N,8,1` using a `FILE <DOS_NAME> <BYTES>\r` header followed by 256-byte binary chunks.
* `dos/LLMTERM.BAS` — QBasic terminal UI (`COM1`/`COM2` toggle via `F2`, `Enter` to send, `Esc` to quit).
* `dos/RECVFILE.BAS` — QBasic `COM1` receiver for `FILE <NAME> <BYTES>` length-framed transfers.

## Host Setup

1. Install dependencies:

   ```bash
   pip install pyserial google-genai
   ```
2. Set your API key in the environment (update `bridge/gemini.py` to read `GEMINI_API_KEY`).
3. Start the bridge. The model argument is optional: if omitted, it starts with the highest configured model in `MODEL_FALLBACKS` and automatically drops down to lower-tier models if the higher-tier model is unavailable. Passing a model argument overrides the starting model before falling back.

   ```bash
   python bridge/gemini.py COM1 [model]
   ```

## MS-DOS 6.22 / QBasic Usage

1. On the MS-DOS 6.22 machine, start the receiver on `COM1`:

   ```bat
   QBASIC /RUN RECVFILE.BAS
   ```
2. From the host PC, send a file using `bridge/send_dos.py` (supplying the serial port, local file path, and target 8.3 DOS filename):

   ```bash
   python bridge/send_dos.py COM1 dos/LLMTERM.BAS LLMTERM.BAS
   ```
3. Quit `RECVFILE.BAS` with `Esc`, then run the chat client:

   ```bat
   QBASIC /RUN LLMTERM.BAS
   ```