import asyncio
import json

import websockets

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

        try:
            async for message in ws:
                data = json.loads(message)
                kind = data.get("type")
                transcript = data.get("text", "")

                if kind == "partial":
                    print(f"\r{transcript}", end="", flush=True)

                elif kind == "final":
                    print(f"\n[FINAL] {transcript}", flush=True)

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
        print("\nDisconnected.")
