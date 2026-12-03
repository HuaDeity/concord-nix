import json
import os
from pathlib import Path
import re
import subprocess
from urllib.error import HTTPError
from urllib.parse import quote
from urllib.request import urlopen


UPSTREAM = "concord-net/concord"
TAG = re.compile(
    r"v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)"
    r"(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?"
    r"(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?"
)


def version_key(tag):
    match = TAG.fullmatch(tag)
    if match is None:
        return None

    major, minor, patch, prerelease = match.groups()
    identifiers = prerelease.split(".") if prerelease else []
    if any(part.isdigit() and part.startswith("0") and len(part) > 1 for part in identifiers):
        return None

    # Stable releases sort after prereleases of the same version. Numeric
    # prerelease identifiers sort before text and compare as integers.
    order = tuple((0, int(part)) if part.isdigit() else (1, part) for part in identifiers)
    return int(major), int(minor), int(patch), prerelease is None, order


def upstream_file(tag, path):
    url = f"https://raw.githubusercontent.com/{UPSTREAM}/{quote(tag, safe='')}/{path}"
    try:
        with urlopen(url, timeout=20) as response:
            return response.read()
    except HTTPError as error:
        if error.code == 404:
            return None
        raise


def replace_once(text, before, after):
    if text.count(before) != 1:
        raise ValueError(f"Expected exactly one occurrence of {before!r}")
    return text.replace(before, after, 1)


def main():
    lock = json.loads(Path("flake.lock").read_text())
    current = lock["nodes"]["concord-src"]["original"]["ref"]
    current_key = version_key(current)
    if current_key is None:
        raise ValueError(f"Invalid current Concord version tag: {current}")

    refs = subprocess.check_output(
        ["git", "ls-remote", "--tags", "--refs", f"https://github.com/{UPSTREAM}.git"],
        text=True,
    )
    tags = [line.split()[1].removeprefix("refs/tags/") for line in refs.splitlines()]
    latest_key, latest = max(
        ((key, tag) for tag in tags if (key := version_key(tag)) is not None),
        default=(current_key, current),
    )
    if latest_key <= current_key:
        print(f"No Concord tag is newer than {current}.")
        return

    flake = Path("flake.nix")
    updated_flake = replace_once(
        flake.read_text(),
        f'url = "github:{UPSTREAM}/{current}";',
        f'url = "github:{UPSTREAM}/{latest}";',
    )
    updated_flake = replace_once(
        updated_flake, f'version = "{current[1:]}";', f'version = "{latest[1:]}";'
    )
    readme = Path("README.md")
    updated_readme = replace_once(
        readme.read_text(),
        f" {current}](https://github.com/{UPSTREAM}/tree/{current})",
        f" {latest}](https://github.com/{UPSTREAM}/tree/{latest})",
    )

    body = [
        f"Updates Concord from `{current}` to `{latest}`.",
        f"[Upstream changes](https://github.com/{UPSTREAM}/compare/{quote(current)}...{quote(latest)})",
    ]
    review = []
    for path in ("rust-toolchain.toml", ".github/actions/ca-bundle/action.yml"):
        before, after = upstream_file(current, path), upstream_file(latest, path)
        if before is None or after is None or before != after:
            url = f"https://github.com/{UPSTREAM}/blob/{quote(latest)}/{path}"
            review.append(f"- Review [`{path}`]({url}) before merging.")
    if review:
        body.extend(["", "Upstream build requirements to review", "", *review])

    flake.write_text(updated_flake)
    readme.write_text(updated_readme)
    Path(os.environ["RUNNER_TEMP"], "concord-update.md").write_text("\n".join(body) + "\n")
    with Path(os.environ["GITHUB_OUTPUT"]).open("a") as output:
        output.write(f"tag={latest}\n")


if __name__ == "__main__":
    main()
