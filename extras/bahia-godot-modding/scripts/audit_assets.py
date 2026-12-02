#!/usr/bin/env python3
"""Valida un manifiesto mínimo de recursos de juego, sin modificarlos."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import sys

FORMATS = {"file", "png", "ogg", "wav", "json"}


def inspect(root, asset):
    if not isinstance(asset, dict) or not isinstance(asset.get("path"), str):
        raise ValueError("cada recurso necesita path")
    raw = asset["path"]
    path = PurePosixPath(raw)
    if path.is_absolute() or not path.parts or "\\" in raw or ".." in path.parts or path.as_posix() != raw or ":" in raw:
        raise ValueError("path debe ser relativo, normalizado y sin escapes")
    fmt = asset.get("format", "file")
    if not isinstance(fmt, str) or fmt not in FORMATS:
        raise ValueError("formato no admitido")
    expected = asset.get("sha256")
    if expected is not None and (not isinstance(expected, str) or not re.fullmatch("[0-9a-fA-F]{64}", expected)):
        raise ValueError("sha256 no válido")
    p = root
    for part in path.parts:
        p /= part
        if p.is_symlink():
            return "ruta con enlace simbólico"
    if not p.is_file() or not p.stat().st_size:
        return "archivo ausente o vacío"
    with p.open("rb") as data:
        header = data.read(12)
        if fmt == "png" and not header.startswith(b"\x89PNG\r\n\x1a\n"):
            return "firma PNG incorrecta"
        if fmt == "ogg" and not header.startswith(b"OggS"):
            return "firma Ogg incorrecta"
        if fmt == "wav" and not (header.startswith(b"RIFF") and header[8:12] == b"WAVE"):
            return "firma WAV incorrecta"
        if expected:
            data.seek(0)
            digest = hashlib.sha256()
            for chunk in iter(lambda: data.read(1024 * 1024), b""):
                digest.update(chunk)
            if digest.hexdigest() != expected.lower():
                return "sha256 no coincide"
    if fmt == "json":
        try:
            json.loads(p.read_text(encoding="utf-8"))
        except (UnicodeError, ValueError):
            return "JSON inválido"
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("manifest", type=Path)
    args = parser.parse_args()
    result = []
    try:
        root = args.project.resolve(strict=True)
        if not root.is_dir():
            raise ValueError("project debe ser una carpeta")
        manifest = json.loads(args.manifest.read_text(encoding="utf-8"))
        entries = manifest.get("assets") if isinstance(manifest, dict) else None
        if not isinstance(entries, list) or not entries:
            raise ValueError("assets debe ser una lista no vacía")
        seen = set()
        for record in entries:
            err = inspect(root, record)
            if record["path"] in seen:
                raise ValueError("recursos duplicados")
            seen.add(record["path"])
            result.append({"path": record["path"], "ok": err is None, "error": err})
    except (OSError, UnicodeError, ValueError) as error:
        print(json.dumps({"error": str(error)}, ensure_ascii=False), file=sys.stderr)
        return 2
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return int(any(not value["ok"] for value in result))


if __name__ == "__main__":
    sys.exit(main())
