#!/usr/bin/env python3
"""Package the tracked MacroSnap app and backend sources without build secrets."""

from __future__ import annotations

import argparse
import os
import subprocess
import zipfile
from pathlib import Path


SKIP_DIRS = {
    ".git",
    ".dart_tool",
    ".cxx",
    ".gradle",
    ".idea",
    ".kotlin",
    ".plugin_symlinks",
    ".symlinks",
    ".vercel",
    "Pods",
    "build",
    "coverage",
    "ephemeral",
    "node_modules",
}
SKIP_NAMES = {
    ".env",
    ".env.local",
    ".env.production",
    "firestore-debug.log",
    "key.properties",
    "local.properties",
    "upload-keystore.jks",
}
SKIP_SUFFIXES = (".aab", ".apk", ".gservices", ".jks", ".keystore", ".p12", ".pem", ".pfx", ".zip", ".log")


def tracked_files(repository: Path, include_working_tree: bool = False):
    args = ["git", "-C", str(repository), "ls-files", "-z", "--cached"]
    if include_working_tree:
        args.extend(["--others", "--exclude-standard"])
    output = subprocess.check_output(
        args,
    )
    seen = set()
    for raw_path in output.split(b"\0"):
        if not raw_path or raw_path in seen:
            continue
        seen.add(raw_path)
        relative = raw_path.decode("utf-8", errors="surrogateescape")
        parts = relative.replace("\\", "/").split("/")
        name = parts[-1]
        if any(part in SKIP_DIRS for part in parts):
            continue
        if name in SKIP_NAMES or name.endswith(SKIP_SUFFIXES) or name.lower().endswith(".zip"):
            continue
        if name.startswith(("firebase-adminsdk", "service-account")):
            continue
        if name.endswith("-service-account.json"):
            continue
        if name.startswith(".env.") and name != ".env.example":
            continue

        source = repository.joinpath(*relative.split("/"))
        if source.is_file():
            yield source, relative.replace(os.sep, "/")


def git_revision(repository: Path) -> str:
    return subprocess.check_output(
        ["git", "-C", str(repository), "rev-parse", "HEAD"], text=True,
    ).strip()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", required=True)
    parser.add_argument("--backend-root", required=True, type=Path)
    parser.add_argument("--source-commit", default="unknown")
    parser.add_argument("--backend-commit", default="unknown")
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--include-working-tree", action="store_true",
                        help="Include non-ignored untracked source files in a local snapshot")
    args = parser.parse_args()

    app_root = Path(__file__).resolve().parents[1]
    backend_root = args.backend_root.resolve()
    package_name = f"MacroSnap-{args.version}"
    files = [
        (path, f"{package_name}/app/{relative}")
        for path, relative in tracked_files(app_root, args.include_working_tree)
    ]
    files.extend(
        (path, f"{package_name}/backend/{relative}")
        for path, relative in tracked_files(backend_root, args.include_working_tree)
    )

    app_commit = args.source_commit if args.source_commit != "unknown" else git_revision(app_root)
    backend_commit = (
        args.backend_commit
        if args.backend_commit != "unknown"
        else git_revision(backend_root)
    )
    metadata = (
        f"MacroSnap source snapshot {args.version}\n\n"
        f"App source commit: {app_commit}\n"
        f"Backend source commit: {backend_commit}\n"
        "This archive contains the app and backend source trees.\n"
        + ("Local working-tree changes are included; commit IDs identify the base revisions.\n"
           if args.include_working_tree else "Only tracked files are included.\n")
        +
        "Build outputs, signing material, local environment files, caches, and Git metadata are excluded.\n"
    )

    args.output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(
        args.output,
        "w",
        compression=zipfile.ZIP_DEFLATED,
        compresslevel=6,
    ) as archive:
        archive.writestr(f"{package_name}/SOURCE_SNAPSHOT.txt", metadata)
        for source, archive_name in files:
            archive.write(source, archive_name)

    with zipfile.ZipFile(args.output) as archive:
        names = archive.namelist()
        if archive.testzip() is not None:
            raise SystemExit("Source ZIP CRC verification failed")
        forbidden = (".apk", ".aab", ".jks", ".keystore", ".p12", ".pem", ".pfx", ".zip")
        if any(name.lower().endswith(forbidden) for name in names):
            raise SystemExit("Source ZIP contains a build or archive artifact")
        if any("/node_modules/" in name or "/.git/" in name for name in names):
            raise SystemExit("Source ZIP contains a cache or Git metadata")
        if not any(name.endswith("/backend/server.js") for name in names):
            raise SystemExit("Backend source missing from source ZIP")

    print(f"{args.output} ({args.output.stat().st_size} bytes; {len(files) + 1} entries)")


if __name__ == "__main__":
    main()
