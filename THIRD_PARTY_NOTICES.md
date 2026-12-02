# Third-Party Notices & Credits

The native macOS GUI wrapper (`src/LiveToMotion.swift`), CLI runner (`src/cli_convert.py`, `run.sh`),
icon generator (`scripts/make_icon.swift`), CLI compatibility shim (`src/gooey_shim.py`), and build scripts
(`build.sh`, `scripts/fetch_deps.sh`) are licensed under the MIT License.

When initialized via `./run.sh` or packaged via `./build.sh`, the project downloads and bundles the
following third-party open-source software, each remaining subject to its own respective license:

1. **MotionPhoto2** by PetrVys
   - Repository: https://github.com/PetrVys/MotionPhoto2
   - Role: Core engine for muxing iPhone Live Photo `.HEIC`/`.JPG` + `.MOV` pairs into Google Motion Photos.
   - License: Subject to the upstream license in the MotionPhoto2 repository.

2. **ExifTool** by Phil Harvey
   - Website: https://exiftool.org
   - Mirror: https://sourceforge.net/projects/exiftool/
   - Role: Preserving EXIF/XMP metadata, timestamps, camera model, and geolocation.
   - License: Perl Artistic License 1.0 / GNU GPL v1+ (dual-licensed).

3. **Python Dependencies** (installed locally into the bundle via PyPI)
   - **lxml** — https://lxml.de (BSD-3-Clause)
   - **PyExifTool** — https://github.com/sylikc/pyexiftool (GPL-3.0-or-later / BSD-3-Clause)
   - **six** — https://github.com/benjaminp/six (MIT)
