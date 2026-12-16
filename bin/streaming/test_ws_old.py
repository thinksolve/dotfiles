import asyncio
import json
import re
import shutil

import websockets


def dedupe_phrases(text: str) -> str:
    # Collapse repeated 4+ word sequences even if attached directly after another word
    return re.sub(r"((?:\S+\s+){3,}\S+?)(?:\s*)\1+", r"\1", text)


def clear_block(prev_rows: int) -> None:
    if prev_rows > 1:
        print(f"\033[{prev_rows - 1}A\r\033[J", end="", flush=True)
    else:
        print("\r\033[K", end="", flush=True)


def render_live(text: str, prev_rows: int) -> int:
    cols = max(shutil.get_terminal_size((80, 24)).columns, 20)
    clear_block(prev_rows)
    print(text, end="", flush=True)
    return max(1, (len(text) + cols - 1) // cols)


def collapse_repeats(text: str) -> str:
    # Collapse repeated 4+ word sequences even if attached without a space
    return re.sub(r"((?:\S+\s+){3,}\S+?)(?:\s*)\1+", r"\1", text)


URI = "ws://127.0.0.1:8010/v1/audio/stream"

# Your existing BlackHole device and downmix settings
AUDIO_INPUT = ":BlackHole 16ch"
CHANNEL_FILTER = "pan=mono|c0=0.5*c0+0.5*c1"

# 3200 bytes = 100ms of 16kHz, mono, signed 16-bit PCM
CHUNK_SIZE = 3200


async def pump_audio(proc, ws):
    """Forward FFmpeg's raw PCM stdout to Phonon."""
    while chunk := await proc.stdout.read(CHUNK_SIZE):
        await ws.send(chunk)

    await proc.wait()

    if proc.returncode != 0:
        raise RuntimeError(f"FFmpeg exited with status {proc.returncode}")

    # Tell Phonon we're finished.
    await ws.send(json.dumps({"type": "end"}))


async def main():
    ffmpeg_cmd = [
        "ffmpeg",
        "-nostdin",
        "-hide_banner",
        "-loglevel",
        "warning",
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
        "-c:a",
        "pcm_s16le",
        "-f",
        "s16le",
        "pipe:1",
    ]

    print("Connecting to Phonon...")

    async with websockets.connect(URI) as ws:
        await ws.send(
            json.dumps(
                {
                    "sample_rate": 16000,
                    "format": "pcm_s16le",
                }
            )
        )

        print("Connected. Starting BlackHole capture...")
        print("Play some audio through your earbuds.")
        print("Press Ctrl-C to stop.\n")

        proc = await asyncio.create_subprocess_exec(
            *ffmpeg_cmd,
            stdout=asyncio.subprocess.PIPE,
        )

        sender = asyncio.create_task(pump_audio(proc, ws))

        last_partial = ""
        last_final = ""
        prev_rows = 0

        try:
            async for message in ws:
                data = json.loads(message)
                kind = data.get("type")
                transcript = data.get("text", "")

                if kind == "partial":
                    clean = dedupe_phrases(" ".join(transcript.split()))
                    if clean and clean != last_partial:
                        prev_rows = render_live(clean, prev_rows)
                        last_partial = clean

                elif kind == "final":
                    clean = dedupe_phrases(" ".join(transcript.split()))
                    if clean and clean != last_final:
                        clear_block(prev_rows)
                        print(f"[FINAL] {clean}", flush=True)
                        last_final = clean
                        last_partial = ""
                        prev_rows = 0

                elif kind == "done":
                    print(f"\n[DONE] {transcript}")
                    break

                elif kind == "error":
                    print(f"\n[ERROR] {data.get('message')}")
                    break

            await sender

        finally:
            if not sender.done():
                sender.cancel()
                await asyncio.gather(sender, return_exceptions=True)

            if proc.returncode is None:
                proc.terminate()
                await proc.wait()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\r\nDisconnected.")
