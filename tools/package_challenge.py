"""Create a small source ZIP for a clean, offline Xcode rehearsal."""

from pathlib import Path
import json
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "PrimoPasso.zip"
PROJECT = "PrimoPasso.xcodeproj"
REQUIRED = {
    PROJECT + "/project.pbxproj",
    PROJECT + "/xcshareddata/xcschemes/PrimoPasso.xcscheme",
    "PrimoPasso/Resources/content-en.json",
    "PrimoPasso/Resources/Assets.xcassets/AppIcon.appiconset/TurinIcon.png",
    "PrimoPasso/Resources/Assets.xcassets/TurinArrival.imageset/TurinArrival.png",
    "PrimoPasso/Resources/Assets.xcassets/TurinScenes.imageset/TurinScenes.png",
    "PrimoPasso/Resources/Assets.xcassets/TurinPlaces.imageset/TurinPlaces.png",
    "PrimoPassoTests/BuddyExchangeTests.swift",
    "PrimoPassoTests/GiuliaChatTests.swift",
    "PrimoPasso/Services/GiuliaLanguage.swift",
    "PrimoPasso/Views/Chat/GiuliaChatView.swift",
    "docs/ARTWORK.md",
    "PrimoPasso/App/PrimoPassoApp.swift",
    "PrimoPassoTests/DeskCheckTests.swift",
    "PrimoPassoUITests/DeskUITests.swift",
    "docs/AI-ASSISTANCE-LOG.md",
}


def source_files():
    for folder in (PROJECT, "PrimoPasso", "PrimoPassoTests", "PrimoPassoUITests"):
        for path in sorted((ROOT / folder).rglob("*")):
            relative = path.relative_to(ROOT)
            if any(part.startswith(".") or part == "xcuserdata" for part in relative.parts):
                continue
            if path.is_symlink():
                raise ValueError(f"Package requires a local file: {relative}")
            if path.is_file():
                yield relative.as_posix()
    yield "docs/AI-ASSISTANCE-LOG.md"
    yield "docs/ARTWORK.md"


def main():
    files = list(source_files())
    if missing := REQUIRED.difference(files):
        sys.exit(f"Missing files: {sorted(missing)}")
    json.loads((ROOT / "PrimoPasso/Resources/content-en.json").read_text())
    project = (ROOT / PROJECT / "project.pbxproj").read_text()
    if "XCRemoteSwiftPackageReference" in project:
        sys.exit("Check remote dependencies before offline judging.")
    OUT.parent.mkdir(exist_ok=True)
    temp = OUT.with_suffix(".tmp")
    with zipfile.ZipFile(temp, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for name in files:
            archive.write(ROOT / name, "PrimoPasso/" + name)
    with zipfile.ZipFile(temp) as archive:
        if bad := archive.testzip():
            sys.exit(f"Corrupt ZIP entry: {bad}")
    size = temp.stat().st_size
    if size > 500_000_000:
        sys.exit(f"Archive too large: {size:,} bytes")
    temp.replace(OUT)
    print(f"{OUT} · {len(files)} files · {size:,} bytes")


if __name__ == "__main__":
    main()
