"""Extract GTA V RPF7 archives (including nested .rpf) to a folder.

Uses the local fivefury copy in tools/pylibs (only RPF/resource modules are imported,
so no extra Python packages are required).

Usage:
    python tools/rpf_extract.py <archive.rpf> <output_dir>

Resource files (.ydr/.yft/.ytd/...) are written in STANDALONE form (with an RSC7
header), which is what Sollumz expects. Nested archives are expanded recursively.
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / 'pylibs'))

from fivefury.rpf import RpfArchive, RpfExportMode  # noqa: E402


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    archive_path = Path(sys.argv[1]).resolve()
    out_dir = Path(sys.argv[2]).resolve()
    if not archive_path.is_file():
        print('Archive not found:', archive_path)
        return 2

    archive = RpfArchive.from_path(archive_path)
    print(f'Opened {archive_path.name}: encryption={archive.encryption.name}, entries={len(archive._index)}')
    files = archive.extract(out_dir, mode=RpfExportMode.STANDALONE, recurse_nested=True)
    print(f'Extracted {len(files)} files to {out_dir}')
    if archive.nested_errors:
        print('Nested archive errors:', archive.nested_errors)
    interesting = {'.yft', '.ydr', '.ydd', '.ytd', '.ybn', '.ymap', '.ytyp', '.meta', '.ymf', '.xml'}
    for path in files:
        if path.suffix.lower() in interesting:
            rel = path.relative_to(out_dir)
            print(f'  {path.stat().st_size:>10}  {rel}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
