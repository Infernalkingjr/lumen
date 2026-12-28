"""The DJ's voice: Kokoro, on this computer. Nothing is sent anywhere.

Runs in the Python that has Kokoro (~/Projects/voice-bridge, only read) as a
program of its own, so its memory is free again when the DJ stops. Reads lines of
{"id", "text", "out"} and answers each with {"id", "seconds"} or {"id", "error"}.
"""
import json
import sys
import wave
from pathlib import Path

HOME = Path(sys.argv[1])


def main():
    import numpy
    import onnxruntime
    from kokoro_onnx import Kokoro

    options = onnxruntime.SessionOptions()
    options.intra_op_num_threads = 4
    options.add_session_config_entry("session.intra_op.allow_spinning", "0")
    kokoro = Kokoro.from_session(
        onnxruntime.InferenceSession(
            str(HOME / "models/kokoro.onnx"), options, providers=["CPUExecutionProvider"]
        ),
        str(HOME / "models/kokoro-voices.bin"),
    )
    try:
        name = (HOME / "voice.txt").read_text().strip()
    except OSError:
        name = ""
    if name not in kokoro.get_voices():
        name = "af_heart"
    for line in sys.stdin:
        job = json.loads(line)
        try:
            sound, rate = kokoro.create(job["text"], voice=name, speed=1.05, lang="en-us")
            loud = float(numpy.sqrt((sound ** 2).mean())) or 1.0
            sound = sound * min(0.13 / loud, 0.9 / float(abs(sound).max() or 1))
            with wave.open(job["out"], "wb") as file:
                file.setnchannels(1)
                file.setsampwidth(2)
                file.setframerate(rate)
                file.writeframes((sound * 32767).astype("<i2").tobytes())
            answer = {"id": job["id"], "seconds": len(sound) / rate}
        except Exception as error:  # noqa: BLE001  one bad line mustn't end the voice
            answer = {"id": job["id"], "error": str(error)[:200]}
        print(json.dumps(answer), flush=True)


main()
