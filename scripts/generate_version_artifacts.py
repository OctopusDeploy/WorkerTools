#!/usr/bin/env python3
"""Write the version artifacts of an image from its versions.json file.

versions.json is the only source of tool versions for an image. This script writes:
    Dockerfile           the default of each `ARG <KEY>_VERSION=` line and of `ARG BASE_IMAGE=`
    Dockerfile           the value of each `LABEL com.octopus.workers.<key>.version=` line
    versions.image.json  the manifest that the image contains at /opt/worker-tools/versions.json
    README.md            the tool list between the GENERATED VERSION TABLE markers
The spec tests read versions.json. Each tool has one test.

Manifest fields (the Windows images use the same fields):
    image, imageSuffix   the published image name and tag suffix
    baseImage            the base image reference, pinned to a digest
    unpinnedNote         optional. The README text for a tool with a null version.
                         The default is "(distro package, updated with the base image)".
    tools.<key>.name     the display name
    tools.<key>.version  the version or release line. Null for a tool that changes with the
                         base image. A null version has no ARG and no label.
    tools.<key>.test     a PowerShell expression. Its output must contain the version.
    tools.<key>.expect   optional. A regex that the output must match instead of the version.
    tools.<key>.note     optional. The README text for this tool if its version is null.

The ARG name comes from the key: "aws-cli" gives AWS_CLI_VERSION and "kubectl-1.32" gives
KUBECTL_1_32_VERSION. Each pinned tool must have an ARG and one LABEL line. Each *_VERSION ARG
and each version LABEL must have a pinned tool.

Usage:
    generate_version_artifacts.py --image-dir ubuntu.24.04          # write the artifacts
    generate_version_artifacts.py --image-dir ubuntu.24.04 --check  # exit 1 if an artifact is not current
"""
import argparse
import json
import re
import sys
from pathlib import Path

README_BEGIN = "<!-- BEGIN GENERATED VERSION TABLE -->"
README_END = "<!-- END GENERATED VERSION TABLE -->"
LABEL_PREFIX = "com.octopus.workers"
BASE_ARG = "BASE_IMAGE"

ARG_RE = re.compile(r"^(\s*ARG\s+)([A-Za-z_][A-Za-z0-9_]*)=(\S*)(.*)$")
LABEL_RE = re.compile(rf'^(\s*LABEL\s+{re.escape(LABEL_PREFIX)}\.)([A-Za-z0-9.-]+)(\.version=)("[^"]*"|\S*)\s*$')
DEFAULT_UNPINNED_NOTE = "(distro package, updated with the base image)"


def arg_name(key: str) -> str:
    return re.sub(r"[^A-Za-z0-9]", "_", key).upper() + "_VERSION"


def load_manifest(path: Path) -> dict:
    manifest = json.loads(path.read_text())
    errors = []
    for field in ("image", "imageSuffix", "baseImage", "tools"):
        if field not in manifest:
            errors.append(f"manifest is missing '{field}'")
    for key, spec in manifest.get("tools", {}).items():
        if not isinstance(spec.get("name"), str):
            errors.append(f"{key}: 'name' must be a string")
        if "version" not in spec or not (spec["version"] is None or isinstance(spec["version"], str)):
            errors.append(f"{key}: 'version' must be a string or null")
        if not isinstance(spec.get("test"), str):
            errors.append(f"{key}: 'test' must be a PowerShell expression string")
    if errors:
        sys.exit("\n".join(f"ERROR {e}" for e in errors))
    return manifest


def rewrite_dockerfile(text: str, args: dict, labels: dict) -> tuple[str, list[str]]:
    """Set the default of each version ARG and the value of each version LABEL.
    Return errors for missing, duplicate and unknown version ARGs and LABELs."""
    seen_args, label_lines, errors, out = set(), {}, [], []
    for line in text.splitlines():
        if m := ARG_RE.match(line):
            name = m.group(2)
            if name in args:
                seen_args.add(name)
                line = f"{m.group(1)}{name}={args[name]}{m.group(4)}"
            elif name.endswith("_VERSION"):
                errors.append(f"Dockerfile ARG {name} has no tool in versions.json")
        elif m := LABEL_RE.match(line):
            key = m.group(2)
            if key in labels:
                label_lines[key] = label_lines.get(key, 0) + 1
                line = f'{m.group(1)}{key}{m.group(3)}"{labels[key]}"'
            else:
                errors.append(f"Dockerfile LABEL {LABEL_PREFIX}.{key}.version has no pinned tool in versions.json")
        out.append(line)
    errors += [f"versions.json pins {name} but the Dockerfile has no 'ARG {name}='"
               for name in args if name not in seen_args]
    errors += [f"versions.json pins {key} but the Dockerfile has no 'LABEL {LABEL_PREFIX}.{key}.version=' line"
               for key in labels if key not in label_lines]
    errors += [f"Dockerfile has {n} 'LABEL {LABEL_PREFIX}.{key}.version=' lines; expected one"
               for key, n in label_lines.items() if n > 1]
    return "\n".join(out) + "\n", errors


def replace_region(text: str, begin: str, end: str, body: str, path: Path) -> str:
    lines = text.splitlines()
    starts = [i for i, l in enumerate(lines) if l.startswith(begin)]
    ends = [i for i, l in enumerate(lines) if l.startswith(end)]
    if len(starts) != 1 or len(ends) != 1 or ends[0] < starts[0]:
        sys.exit(f"ERROR {path}: expected one '{begin}' followed by one '{end}'")
    return "\n".join(lines[: starts[0] + 1] + body.splitlines() + lines[ends[0]:]) + "\n"


def readme_block(tools: dict, unpinned_note: str) -> str:
    rows = []
    for spec in sorted(tools.values(), key=lambda s: s["name"].lower()):
        version = spec["version"] if spec["version"] is not None else spec.get("note", unpinned_note)
        rows.append(f"- {spec['name']} {version}")
    return "\n".join(rows)


def image_artifact(manifest: dict) -> str:
    artifact = {
        "image": manifest["image"],
        "imageSuffix": manifest["imageSuffix"],
        "baseImage": manifest["baseImage"],
        "tools": {k: {"name": v["name"], "version": v["version"]} for k, v in manifest["tools"].items()},
    }
    return json.dumps(artifact, indent=2) + "\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--image-dir", required=True, help="the directory that contains versions.json, Dockerfile and README.md")
    ap.add_argument("--check", action="store_true", help="do not write files; exit 1 if an artifact is not current")
    args = ap.parse_args()

    img_dir = Path(args.image_dir)
    manifest = load_manifest(img_dir / "versions.json")
    tools = manifest["tools"]

    pinned = {k: v["version"] for k, v in tools.items() if v["version"] is not None}
    args_wanted = {arg_name(k): version for k, version in pinned.items()}
    args_wanted[BASE_ARG] = manifest["baseImage"]

    dockerfile = img_dir / "Dockerfile"
    readme = img_dir / "README.md"
    artifact = img_dir / "versions.image.json"

    df_text, errors = rewrite_dockerfile(dockerfile.read_text(), args_wanted, pinned)
    if errors:
        sys.exit("\n".join(f"ERROR {e}" for e in errors))
    rm_text = replace_region(readme.read_text(), README_BEGIN, README_END,
                             readme_block(tools, manifest.get("unpinnedNote", DEFAULT_UNPINNED_NOTE)), readme)

    outputs = {dockerfile: df_text, readme: rm_text, artifact: image_artifact(manifest)}
    stale = [p for p, text in outputs.items() if not p.exists() or p.read_text() != text]

    if args.check:
        for p in outputs:
            print(f"CHECK {p}: {'DRIFT' if p in stale else 'ok'}")
        if stale:
            print(f"Run: python3 scripts/generate_version_artifacts.py --image-dir {args.image_dir}")
        sys.exit(1 if stale else 0)

    for p in stale:
        p.write_text(outputs[p])
    print(f"{len(tools)} tools ({len(pinned)} pinned): "
          + (", ".join(f"updated {p}" for p in stale) if stale else "everything up to date"))


if __name__ == "__main__":
    main()
