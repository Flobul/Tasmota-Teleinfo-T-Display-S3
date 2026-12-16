"""One source, two standalone deployments. No templating on device."""

import argparse
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERSION = "3.0.0"


def code(mode):
    out = []
    for name in (
        "config",
        "data",
        "history",
        "storage",
        "native",
        "ingest",
        "ui",
        "navigation",
        "web",
    ):
        if name == "native" and mode != "local":
            continue
        selected = None
        for line in (ROOT / "src" / (name + ".inc")).read_text().splitlines():
            if line in ("#@local", "#@mqtt", "#@end"):
                selected = None if line == "#@end" else line[2:]
                continue
            if selected in (None, mode):
                out.append(
                    line.replace("@VERSION@", VERSION)
                    .replace("@MODE@", mode.upper())
                    .replace("@mode@", mode)
                )
        assert selected is None, name
    return ("\n".join(out).strip() + "\n").encode()


def build(check=False, dest=None):
    for mode in ("local", "mqtt"):
        app = ROOT / f"tic_{mode}.be"
        content = code(mode)
        if check:
            if content != app.read_bytes():
                sys.exit(f"{app.name}: source modifiée, relancer tools/build.py")
        else:
            app.write_bytes(content)
        if dest:
            dest.mkdir(parents=True, exist_ok=True)
            boot = (ROOT / "autoexec.be").read_bytes()
            old = b"var tic_file='tic_local.be'"
            assert boot.count(old) == 1
            boot = boot.replace(old, f"var tic_file='{app.name}'".encode())
            entries = {"autoexec.be": boot, app.name: content}
            output = dest / f"TIC-{VERSION}-{mode.upper()}.zip"
            with zipfile.ZipFile(output, "w") as archive:
                for name, data in entries.items():
                    archive.writestr(
                        zipfile.ZipInfo(name), data, compress_type=zipfile.ZIP_DEFLATED
                    )
            with zipfile.ZipFile(output) as archive:
                assert archive.testzip() is None and archive.namelist() == list(entries)
                for name, data in entries.items():
                    assert archive.read(name) == data
            print(
                output.name, len(content), "octets Berry", len(boot), "octets lanceur"
            )


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--dist", type=Path)
    args = ap.parse_args()
    build(args.check, args.dist)
