import hashlib, json, sys
from pathlib import Path

folder = Path(sys.argv[1] if len(sys.argv) > 1 else "web")
manifest = {}

for p in sorted(folder.glob("*.pck")):
    if p.stem == "index":  # base pack is loaded by the web template itself
        continue
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    manifest[p.name] = {"version": h.hexdigest()[:12], "size": p.stat().st_size}

(folder / "packs.json").write_text(json.dumps(manifest, indent=2))
print(json.dumps(manifest, indent=2))