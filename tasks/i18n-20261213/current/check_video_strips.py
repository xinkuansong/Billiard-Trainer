"""Read all decoded frames of the c042 402 x 786 teaching-video sample.

These checks cover timing, strip position and presence. They do not infer
what the text says. Review the exported originals for readability and terms.
"""
import argparse
from fractions import Fraction
from hashlib import sha256
import json
from pathlib import Path
import subprocess


def inspect_rows(frames, count, fps):
    width, header, footer = 402, 25, 45
    frame_size = width * (header + footer)
    if count <= fps * 3 or len(frames) != count * frame_size:
        raise ValueError("Unexpected frame count or row size")
    reveal = fps * 3 // 2
    for i in range(count):
        row = frames[i * frame_size:(i + 1) * frame_size]
        if max(row[:width * header]) < 128:
            raise ValueError(f"Progress row is blank at frame {i}")
        peak = max(row[width * header:])
        # Allow codec ringing at the border of the black observation strip.
        if (i < reveal and peak >= 64) or (i >= reveal and peak < 128):
            raise ValueError(f"Unexpected HUD at frame {i}, peak {peak}")
    return {"frames": count, "progress": count, "observe": reveal, "parameters": count - reveal}


def inspect_movie(path, fps):
    probe = subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
        "stream=codec_name,width,height,nb_frames,avg_frame_rate", "-of", "json", path])
    stream, = json.loads(probe)["streams"]
    if (stream["codec_name"], stream["width"], stream["height"],
            Fraction(stream["avg_frame_rate"])) != ("h264", 402, 786, fps):
        raise ValueError(f"Unexpected movie format {stream}")
    rows = subprocess.check_output([
        "ffmpeg", "-nostdin", "-v", "error", "-threads", "1", "-i", path,
        "-map", "0:v:0", "-vf", "crop=402:70:0:716", "-pix_fmt", "gray",
        "-fps_mode", "passthrough", "-f", "rawvideo", "-"])
    return {"file": path.name, "sha256": sha256(path.read_bytes()).hexdigest(), "fps": fps,
            **inspect_rows(rows, int(stream["nb_frames"]), fps)}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("movies", type=Path, nargs="+")
    parser.add_argument("--fps", type=int, choices=(12, 30), default=12)
    args = parser.parse_args()
    report = [inspect_movie(p, args.fps) for p in args.movies]
    if len({r["frames"] for r in report}) != 1:
        raise ValueError("Frame count changed across languages")
    print(json.dumps(report, indent=2))
