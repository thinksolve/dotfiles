import asyncio
import json
import os
import shutil
import signal
import sys

import websockets

URI = "ws://127.0.0.1:8010/v1/audio/stream"
AUDIO_INPUT = ":BlackHole 16ch"
CHANNEL_FILTER = "pan=mono|c0=0.5*c0+0.5*c1"
CHUNK_SIZE = 3200  # 100 ms of 16 kHz mono s16le

FFMPEG = [
    "ffmpeg",
    "-nostdin",
    "-hide_banner",
    "-loglevel",
    "error",
    "-f",
    "avfoundation",
    "-i",
    AUDIO_INPUT,
    "-af",
    CHANNEL_FILTER,
    "-ar",
    "16000",
    "-ac",
    "1",
    "-f",
    "s16le",
    "pipe:1",
]

LIVE = sys.stderr.isatty()  # live preview only when someone is watching


def live(text):
    if LIVE:
        cols = shutil.get_terminal_size((80, 24)).columns
        print("\r\033[K" + text[-(cols - 4) :], end="", file=sys.stderr, flush=True)


def clear_live():
    if LIVE:
        print("\r\033[K", end="", file=sys.stderr, flush=True)


async def pump_audio(proc, ws):
    while chunk := await proc.stdout.read(CHUNK_SIZE):
        await ws.send(chunk)
    await proc.wait()  # ffmpeg exits 255 on SIGINT; that's normal
    await ws.send(json.dumps({"type": "end"}))


async def main():
    loop = asyncio.get_running_loop()
    proc, stopping = None, False

    def stop():
        nonlocal stopping
        stopping = True
        if proc and proc.returncode is None:
            proc.send_signal(signal.SIGINT)  # ffmpeg flushes and closes the pipe

    for sig in (signal.SIGINT, signal.SIGTERM):
        loop.add_signal_handler(sig, stop)

    finals = []
    async with websockets.connect(URI) as ws:
        await ws.send(json.dumps({"sample_rate": 16000, "format": "pcm_s16le"}))
        proc = await asyncio.create_subprocess_exec(
            *FFMPEG,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.DEVNULL,
            start_new_session=True,  # Ctrl-C reaches only us, not ffmpeg
        )
        if stopping:
            stop()
        sender = asyncio.create_task(pump_audio(proc, ws))
        try:
            async for message in ws:
                if os.environ.get("DEBUG"):
                    print(message, file=sys.stderr, flush=True)
                data = json.loads(message)
                kind = data.get("type")
                text = " ".join((data.get("text") or "").split())
                if kind == "partial" and text:
                    live(text)
                elif kind == "final" and text:
                    clear_live()
                    finals.append(text)
                    print(text, flush=True)  # stdout: transcript only
                elif kind == "done":
                    clear_live()
                    if not finals and text:  # short clip with no finals
                        print(text, flush=True)
                    break
                elif kind == "error":
                    clear_live()
                    print(f"error: {data.get('message')}", file=sys.stderr)
                    break
            await sender
        finally:
            if proc.returncode is None:
                proc.kill()


if __name__ == "__main__":
    asyncio.run(main())
