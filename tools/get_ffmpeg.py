"""Fetches ffmpeg for Share's videos (scripts/bar/share.gd: MP4 with sound) into ffmpeg/ beside the
project (not in git: about 150 MB). The GPL build from BtbN's FFmpeg-Builds (it has H.264, which
every social site takes; the game's own code is GPL too, and ffmpeg's only run as a program),
with its licence beside it. Run once: python tools/get_ffmpeg.py
"""
import io
import pathlib
import sys
import urllib.request
import zipfile

URL = "https://github.com/BtbN/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip"
HERE = pathlib.Path(__file__).resolve().parent.parent / "ffmpeg"


def main() -> int:
    HERE.mkdir(exist_ok=True)
    print("Fetching", URL)
    request = urllib.request.Request(URL, headers={"User-Agent": "ktbt-tools"})
    with urllib.request.urlopen(request, timeout=600) as reply:
        data = reply.read()
    print("Got %.1f MB" % (len(data) / 1e6))
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        wanted = {"bin/ffmpeg.exe": "ffmpeg.exe", "LICENSE.txt": "LICENSE.txt"}
        found = 0
        for name in archive.namelist():
            for tail, out in wanted.items():
                if name.endswith("/" + tail):
                    (HERE / out).write_bytes(archive.read(name))
                    print("Wrote", HERE / out)
                    found += 1
    if found < len(wanted):
        print("The archive didn't have ffmpeg.exe and its licence where expected.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
