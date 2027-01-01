"""Build the installable ZIP from a closed list of files."""
import hashlib
from pathlib import Path
import zipfile

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "addons/smart_regeneration"
FILES = ["LICENSE", "plugin.cfg", "plugin.gd", "core/merge.gd", "core/anchor.gd", "editor/review.gd",
         "scene/nodes.gd", "scene/regeneration.gd", "scene/transaction.gd"]
FILES += [path + ".uid" for path in FILES if path.endswith(".gd")]


def build():
    if (ROOT / "LICENSE").read_bytes() != (ADDON / "LICENSE").read_bytes():
        raise ValueError("License copies differ")
    if 'version="0.2.0"' not in (ADDON / "plugin.cfg").read_text():
        raise ValueError("Check release version")
    output = ROOT / "dist/godot-smart-regeneration-v0.2.0.zip"
    output.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(output, "w") as archive:
        for name in sorted(FILES):
            path = ADDON / name
            if path.is_symlink() or not path.is_file():
                raise ValueError(name)
            info = zipfile.ZipInfo(path.relative_to(ROOT).as_posix(), (2027, 1, 1, 0, 0, 0))
            info.external_attr = 0o100644 << 16
            archive.writestr(info, path.read_bytes(), compress_type=zipfile.ZIP_DEFLATED)
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    output.with_suffix(".zip.sha256").write_text(f"{digest}  {output.name}\n")
    print(output.name, digest)


if __name__ == "__main__":
    build()
