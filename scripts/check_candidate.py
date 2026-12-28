"""Check the staged simulator routes and their public data after packaging."""

import re
import sys
from pathlib import Path

from check_site_shell import problems
from redirect_stubs import read_renamed_paths

# Space-separated static files in each simulator's data directory.
PAYLOADS = {
    "public-pay": "",
    "administrative-reform": "manifest.json",
    "justitie": (
        "instante.json admin-attributes.bin admin-adjacency.bin admin-candidacy.bin "
        "admin-manifest.json admin-attributes.json court-distance.bin"
    ),
    "transport": (
        "journey.json health.json admin-manifest.json admin-attributes.bin admin-adjacency.bin "
        "admin-candidacy.bin road-time.bin road-time.json cost-inputs.json rail-lines.geojson "
        "rail-stations.geojson roads.geojson roads-county.geojson"
    ),
    "impozit-teren": "cod-fiscal.json manifest.json valoare-bc.json impozit-bc.json pib.json",
    "deconcentrare": "deconcentrare.json",
    "companii-stat": "companii-stat.json",
}


def check(root: Path) -> None:
    for name in ("index.html", "brief.html", "privacy.html", "en/index.html"):
        if problems((root / name).read_text()):
            raise ValueError(f"Invalid site shell in {name}")
    for href in re.findall(r'href="([a-z-]+/)"', (root / "index.html").read_text()):
        if not (root / href / "index.html").is_file():
            raise ValueError(f"Missing landing page target: {href}")
    for old, new in read_renamed_paths().items():
        if not (root / old / "index.html").is_file() or not (root / new / "index.html").is_file():
            raise ValueError(f"Missing redirect or destination: {old}")
    icon = (root / "favicon.svg").read_bytes()
    for name, required in PAYLOADS.items():
        app = root / name
        html = (app / "index.html").read_text()
        if problems(html) or not icon or (app / "favicon.svg").read_bytes() != icon:
            raise ValueError(f"Broken shell or icon: {name}")
        assets = re.findall(r'(?:src|href)="(/romania-reforms/[^"]+)"', html)
        if not any(path.endswith(".js") for path in assets):
            raise ValueError(f"Missing entry script for {name}")
        for path in assets:
            if not (root.parent / path.lstrip("/")).stat().st_size:
                raise ValueError(f"Empty asset: {path}")
        for filename in required.split():
            if not (app / "data" / filename).stat().st_size:
                raise ValueError(f"Empty payload: {name}/{filename}")


if __name__ == "__main__":
    check(Path(sys.argv[1]))
