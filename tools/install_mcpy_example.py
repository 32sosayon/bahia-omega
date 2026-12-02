#!/usr/bin/env python3
"""Install the pinned upstream example into an empty optional local folder."""
from hashlib import sha256
from pathlib import Path, PurePosixPath
from tempfile import TemporaryDirectory
import io
import re
import tarfile
import urllib.request

REV = "d482ff660326fc9050d86cad5443f83f415eb3db"
URL = f"https://codeload.github.com/obiwac/python-minecraft-clone/tar.gz/{REV}"
SHA = "8931bcfae16b883eca7da91a748943dbd3baebc19024d3d3144fef1717603495"

def main() -> None:
    dest = Path(__file__).resolve().parents[1] / "mcpy_sample"
    if dest.exists():
        raise SystemExit("mcpy_sample ya existe y no se va a sobrescribir.")
    print(f"Descargando el ejemplo MCPY de la revisión {REV}…")
    with urllib.request.urlopen(URL, timeout=30) as response:
        content = response.read(12_000_001)
    if len(content) > 12_000_000 or sha256(content).hexdigest() != SHA:
        raise SystemExit("El archivo de ejemplo no coincide con la revisión verificada.")
    with TemporaryDirectory(dir=dest.parent) as stage:
        root = Path(stage) / "mcpy_sample"
        root.mkdir()
        with tarfile.open(fileobj=io.BytesIO(content), mode="r:gz") as archive:
            count = 0
            for member in archive:
                parts = PurePosixPath(member.name).parts
                if len(parts) != 6 or parts[1:3] != ("community", "save"):
                    continue
                if not member.isfile() or member.size > 262144:
                    continue
                if not re.fullmatch(r"[0-9a-z]{1,2}/[0-9a-z]{1,2}/c\.-?[0-9a-z]+\.-?[0-9a-z]+\.dat", "/".join(parts[3:])):
                    continue
                out = root.joinpath(*parts[3:])
                out.parent.mkdir(parents=True, exist_ok=True)
                with archive.extractfile(member) as f:
                    out.write_bytes(f.read())
                count += 1
        if count != 64 or not (root / "0/0/c.0.0.dat").is_file():
            raise SystemExit("Cantidad o geometría inesperada en el archivo de ejemplo.")
        (root / "ORIGEN.txt").write_text(f"{URL}\nRevisión {REV}\nAviso MIT en docs/third_party/MCPY-MIT.txt.\n", encoding="utf-8")
        if dest.exists():
            raise SystemExit("No se sustituyó un ejemplo local existente.")
        root.rename(dest)
    print(f"Listo: {count} sectores NBT. Abre Bahía Omega y pulsa F6.")

if __name__ == "__main__":
    main()
