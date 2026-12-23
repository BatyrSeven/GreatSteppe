"""Make the RU store trailer and a set of unaltered screenshots. No network access."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
import wave

ROOT = Path(__file__).resolve().parents[2]
DIRECTOR = Path(__file__).with_name("session.gd")
FPS = 30
HZ = 48000
SAMPLES = HZ // FPS
MUSIC = ROOT / "valley/audio/shu.ogg"
ENTRY = 42.34
# Each anchor is one of the in-game camera marks from session.gd.
# Offsets and lengths are entire frames. No time remapping or animated stills.
CUTS = [
    ("parade", "yurts-in", 11, 116),
    ("crossing", "steppe-outlook", 8, 263),
    ("crossing", "summer-in", 15, 85),
    ("parade", "walls-in", 26, 84),
    ("merchants", "town", -58, 255),
    ("parade", "riders-in", 27, 81),
    ("fight", "officers", -30, 522),
    ("frost", "autumn", -24, 42),
    ("frost", "winter", -39, 39),
    ("frost", "frost-in", 31, 85),
    ("pact", "parley", -36, 186),
    ("inheritance", "election", -28, 82),
    ("inheritance", "steppe-united", -69, 104),
    ("title", "title-in", 8, 124),
]
SCREENS = [
    ("parade", "yurts"),
    ("crossing", "summer-road"),
    ("fight", "lances"),
    ("merchants", "town"),
    ("frost", "winter-hills"),
    ("pact", "joined"),
    ("parade", "great-city"),
    ("merchants", "market"),
    ("fight", "battle"),
    ("pact", "paths"),
    ("inheritance", "election"),
    ("frost", "winter"),
]
POSTER = 88
# Keep the engagement a little lower than the quieter map scenes.
GAIN_DB = {"officers": -1.65, "summer-in": 1.6, "title-in": -2.2,
           "parley": -5.3, "election": -6.8, "steppe-united": -7.1, "town": -2.0, "yurts-in": -3.0}


def sha(file):
    h = hashlib.sha256()
    with file.open("rb") as stream:
        for block in iter(lambda: stream.read(1048576), b""):
            h.update(block)
    return h.hexdigest().upper()


def require(valid, message):
    if not valid:
        raise ValueError(str(message))


def read(path):
    return json.loads(path.read_text("utf-8-sig"))


def verify(file, expected):
    require(sha(file) == expected, file)


def picture(path):
    with path.open("rb") as stream:
        data = stream.read(24)
    require(data[:8] == b"\x89PNG\r\n\x1a\n" and struct.unpack(">2I", data[16:24]) == (1920, 1080), path)
    return sha(path)


def content(source):
    meta, marks, identity = {}, {}, None
    director = sha(DIRECTOR)
    for name in dict.fromkeys(row[0] for row in CUTS):
        folder = source / name
        entry = read(folder / "capture.json")
        require(entry["name"] == name and entry["director"] == director, name)
        require((entry["width"], entry["height"], entry["fps"]) == (1920, 1080, FPS), name)
        key = tuple(entry[k] for k in ("commit", "package", "version", "engine", "format"))
        require(not identity or key == identity, "Mixed builds or recording formats")
        identity = key
        verify(folder / "studio.log", entry["log_sha256"])
        verify(folder / "edits.json", entry["markers_sha256"])
        verify(folder / "Campaign.exe", entry["package"])
        events = read(folder / "edits.json")
        frames = [row["frame"] for row in events]
        require(events[-1]["label"] == "end" and frames[-1] == entry["frames"], name)
        require(frames == sorted(frames) and frames[0] > 0, "Invalid marker order")
        shots = {row["label"]: row for row in events}
        require(len(shots) == len(events), "Duplicate shot")
        for row in events:
            if "file" in row:
                require(row["file"] == row["label"] + ".png" and re.fullmatch(r"[a-z-]+", row["label"]), row)
                require(row["sha256"] == picture(folder / row["file"]), row["label"])
                if entry["format"] == "png":
                    verify(folder / ("film%08d.png" % (row["frame"] - 1)), row["sha256"])
        meta[name] = entry
        marks[name] = shots
    require(identity[-1] in ("avi", "png"), "Complete movie takes are required")
    edits, cursor = [], 0
    for name, anchor, offset, length in CUTS:
        # Movie Maker counts from zero, the director after frame_post_draw from one.
        first = marks[name][anchor]["frame"] - 1 + offset
        require(0 <= first < first + length <= meta[name]["frames"], anchor)
        edits.append(dict(take=name, anchor=anchor, start=first, frames=length, out=cursor))
        cursor += length
    return meta, marks, edits, cursor


def command(*args):
    p = subprocess.run([str(arg) for arg in args], stdout=subprocess.PIPE,
                       stderr=subprocess.STDOUT, encoding="utf-8", errors="replace", check=False)
    if p.returncode:
        raise RuntimeError(p.stdout[-2200:])
    return p.stdout


def export_screens(source, dest, marks):
    folder = dest / "screens"
    folder.mkdir()
    manifest = []
    for index, (name, tag) in enumerate(SCREENS, 1):
        marker = marks[name][tag]
        target = folder / f"{index:02d}-{tag}.png"
        shutil.copyfile(source / name / marker["file"], target)
        require(picture(target) == marker["sha256"], target)
        manifest.append(dict(take=name, **marker, path=target.relative_to(dest).as_posix()))
    return manifest


def levels(ff, source):
    report = command(ff, "-nostdin", "-hide_banner", "-nostats", "-i", source, "-vn", "-af",
                     "loudnorm=I=-16:LRA=12:TP=-1.8:print_format=json", "-f", "null", "-")
    data = json.loads(re.search(r'\{\s*"input_i"[^}]+\}', report).group())
    values = {k: float(data["input_" + k]) for k in ("i", "tp", "lra")}
    require(all(math.isfinite(x) for x in values.values()), "Empty mix")
    return values


def mix(ff, source, temp, edits, frames, fmt):
    inputs, filters = [], []
    for i, shot in enumerate(edits):
        folder = source / shot["take"]
        path = folder / ("film.avi" if fmt == "avi" else "film.wav")
        inputs.extend(["-i", path])
        start = shot["start"] * SAMPLES
        count = shot["frames"] * SAMPLES
        gain = 6.6 + GAIN_DB.get(shot["anchor"], 0)
        # Let room sound rise before a cut. Keep the tail on the actual last shot.
        fade = min(count // 5, 3900)
        tail = 50000 if i == len(edits)-1 else fade
        filters.append(f"[{i}:a]atrim=start_sample={start}:end_sample={start+count},asetpts=N/SR/TB,"
                       f"aformat=sample_fmts=fltp:sample_rates={HZ}:channel_layouts=stereo,"
                       f"volume={gain}dB,afade=t=in:ss=0:ns={fade},"
                       f"afade=t=out:ss={count-tail}:ns={tail}[fx{i}]")
    n = len(edits)
    filters.append("".join(f"[fx{i}]" for i in range(n)) + f"concat=n={n}:v=0:a=1[natural]")
    filters.append(f"[{n}:a]atrim=start_sample={round(ENTRY*HZ)},asetpts=N/SR/TB,"
                   f"afade=t=in:d=0.71,afade=t=out:st={frames/FPS-1.36:.6f}:d=1.36[music]")
    filters.append("[natural][music]amix=inputs=2:normalize=0:duration=first[score]")
    full = temp / "scene.wav"
    command(ff, "-v", "error", "-xerror", "-nostdin", *inputs, "-i", MUSIC, "-filter_complex",
            ";".join(filters), "-map", "[score]", "-c:a", "pcm_f32le", full)
    before = levels(ff, full)
    gain = min(5.5, -16.35 - before["i"])
    mixdown = temp / "master.wav"
    command(ff, "-v", "error", "-xerror", "-nostdin", "-i", full, "-af",
            f"volume={gain:.4f}dB,aresample=192000,alimiter=limit=0.802:level=0:attack=6:release=97:"
            f"latency=1,aresample={HZ}", "-ar", HZ, "-c:a", "pcm_s16le", mixdown)
    with wave.open(str(mixdown)) as result:
        require(result.getnchannels() == 2 and result.getframerate() == HZ, "Invalid audio format")
        require(result.getnframes() == frames*SAMPLES,
                f"Audio length differs by {result.getnframes()-frames*SAMPLES} samples")
    return mixdown, dict(music_sha256=sha(MUSIC), start_seconds=ENTRY, before=before, gain_db=round(gain, 4))


def frames_to_encoder(ff, source, fmt, shot, encoder):
    folder = source / shot["take"]
    start = shot["start"]
    length = shot["frames"]
    if fmt == "avi":
        # Seek to an exact second. Trim in frame counts, without fractional seeks.
        inputs = ["-ss", str(start // FPS), "-i", folder / "film.avi"]
        video = (f"trim=start_frame={start%FPS},setpts=N/({FPS}*TB),"
                 "scale=in_range=full:out_range=limited:in_color_matrix=bt601:out_color_matrix=bt709")
    else:
        inputs = ["-framerate", FPS, "-start_number", start, "-start_number_range", 1,
                  "-i", folder / "film%08d.png"]
        video = "scale=in_range=full:out_range=limited:out_color_matrix=bt709"
    args = [ff, "-loglevel", "error", "-xerror", "-nostdin", "-threads", 3,
            *inputs, "-an", "-vf", video + ",format=yuv420p", "-fps_mode", "passthrough",
            "-frames:v", length, "-c:v", "rawvideo", "-threads", 2, "-f", "rawvideo", "pipe:1"]
    expected = length * 1920 * 1080 * 3 // 2
    sent = 0
    # Decode one segment at a time. A single x264 run avoids seams and keeps
    # keyframes independent of the source codec. No full movie held in RAM.
    with subprocess.Popen([str(part) for part in args], stdout=subprocess.PIPE) as decoder:
        try:
            for data in iter(lambda: decoder.stdout.read(1048576), b""):
                encoder.write(data)
                sent += len(data)
            require(decoder.wait() == 0 and sent == expected, f"Short shot {shot['anchor']}")
        finally:
            if decoder.poll() is None:
                decoder.kill()


def encode(ff, source, movie, sound, edits, frames, fmt):
    fade = f"fade=t=out:start_frame={frames-21}:nb_frames=20"
    args = [ff, "-loglevel", "error", "-xerror", "-nostdin", "-f", "rawvideo", "-framerate", FPS,
            "-s:v", "1920x1080", "-pix_fmt", "yuv420p", "-i", "pipe:0", "-i", sound,
            "-map", "0:v", "-map", "1:a", "-vf", fade, "-c:v", "libx264", "-profile:v", "high",
            "-preset", "medium", "-threads", 5, "-g", 60, "-crf", 15, "-maxrate", "48M", "-bufsize", "96M",
            "-pix_fmt", "yuv420p", "-x264-params", "colorprim=bt709:transfer=bt709:colormatrix=bt709",
            "-colorspace", "bt709", "-color_trc", "bt709", "-color_primaries", "bt709",
            "-c:a", "aac", "-b:a", "288k", "-ar", HZ, "-ac", 2, "-movflags", "+faststart", movie]
    with subprocess.Popen([str(part) for part in args], stdin=subprocess.PIPE) as encoder:
        try:
            for shot in edits:
                print("Encoding", shot["anchor"], shot["out"], shot["frames"], flush=True)
                frames_to_encoder(ff, source, fmt, shot, encoder.stdin)
            encoder.stdin.close()
            require(encoder.wait() == 0, "Encoding failed")
        finally:
            if encoder.poll() is None:
                encoder.kill()


def verify_media(ff, movie, frames):
    # Decode both streams to EOF and measure the encoded AAC, not the WAV.
    output = command(ff, "-hide_banner", "-nostdin", "-xerror", "-nostats", "-threads", 4,
                     "-i", movie, "-progress", "pipe:1", "-f", "null", "-")
    streams = output.split("Stream mapping:")[0]
    video = next(s.strip() for s in streams.splitlines() if "Video: h264" in s)
    audio = next(s.strip() for s in streams.splitlines() if "Audio: aac" in s)
    require(all(t in video for t in ("1920x1080", "yuv420p", "bt709", "30 fps")), video)
    require("48000 Hz, stereo" in audio, audio)
    number = int(re.findall(r"(?m)^frame=(\d+)", output)[-1])
    require(number == frames and "progress=end" in output, "Incomplete video")
    rate = int(re.search(r"(\d+) kb/s", video).group(1))
    require(rate >= 5000, video)
    measured = levels(ff, movie)
    require(-19.0 < measured["i"] < -13.5 and measured["tp"] < -0.45, measured)
    return dict(width=1920, height=1080, fps=FPS, frames=number, seconds=round(number/FPS, 4),
                kbps=rate, video=video, audio=audio, loudness=measured, sha256=sha(movie), bytes=movie.stat().st_size)


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    opts = parser.parse_args()
    source = opts.source.resolve()
    dest = opts.destination.resolve()
    ff = opts.ffmpeg
    require((ROOT / "builds") in dest.parents and not dest.exists(), "Choose a fresh folder under builds")
    meta, marks, edits, frames = content(source)
    require(meta["parade"]["commit"] == command("git", "-C", ROOT, "rev-parse",
                                               meta["parade"]["commit"]).strip(), "Unknown build")
    recording = meta["parade"]
    music = read(ROOT / "docs/qa/music/shu.json")
    verify(MUSIC, music["sha256"].upper())
    version = command(ff, "-version").splitlines()[0]
    # Use one volume so the finished folder can be renamed after the last check.
    with tempfile.TemporaryDirectory(dir=dest.parent, prefix="assembly-") as scratch:
        temp = Path(scratch)
        target = temp / "verified"
        target.mkdir()
        movie = target / "GreatSteppe-gameplay-ru.mp4"
        poster = target / "poster.png"
        screens = export_screens(source, target, marks)
        sound, track = mix(ff, source, temp, edits, frames, recording["format"])
        print("Premix", track, flush=True)
        encode(ff, source, movie, sound, edits, frames, recording["format"])
        result = verify_media(ff, movie, frames)
        command(ff, "-nostdin", "-v", "error", "-i", movie, "-vf", f"select=eq(n\\,{POSTER})",
                "-frames:v", 1, "-an", "-update", 1, poster)
        proof = dict(game=recording["package"], commit=recording["commit"], version=recording["version"],
                     takes=meta, shots=edits, music=track, movie=result,
                     poster=dict(frame_index=POSTER, sha256=picture(poster)), screens=screens,
                     encoder=version, assembly=sha(Path(__file__)))
        (target / "media.json").write_text(json.dumps(proof, indent=2, ensure_ascii=False)+"\n", encoding="utf-8", newline="\n")
        require(not dest.exists(), dest)
        target.rename(dest)
        print("Decoded", result, flush=True)
        print("Verified", dest)


if __name__ == "__main__":
    run()
