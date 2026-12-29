#!/usr/bin/env python3
"""Report Ruby and Rails lifecycle updates not covered by Renovate."""

import argparse
import datetime as dt
import json
import re
import sys
import urllib.request
from pathlib import Path

URLS = {
    "ruby": "https://endoflife.date/api/ruby.json",
    "rails": "https://endoflife.date/api/rails.json",
}
FILES = {
    "ruby": "Dockerfile, docker/dev/Dockerfile, Gemfile, Gemfile.lock, .rubocop.yml, README.md, CLAUDE.md",
    "rails": "Gemfile, Gemfile.lock, config/application.rb の load_defaults, README.md, CLAUDE.md",
}


class CheckError(Exception):
    pass


def fetch(name: str, data_dir: Path | None) -> list[dict]:
    try:
        if data_dir is not None:
            raw = (data_dir / f"{name}.json").read_bytes()
        else:
            with urllib.request.urlopen(URLS[name], timeout=20) as response:
                raw = response.read()
        data = json.loads(raw)
    except Exception as exc:
        raise CheckError(f"{name}.json を取得または読み込みできません: {exc}") from exc
    if not isinstance(data, list) or not all(isinstance(item, dict) for item in data):
        raise CheckError(f"{name}.json の形式が正しくありません")
    return data


def version(value: object, label: str) -> tuple[int, ...]:
    if not isinstance(value, str) or not re.fullmatch(r"\d+(?:\.\d+)+", value):
        raise CheckError(f"{label} の版を読めません: {value!r}")
    return tuple(map(int, value.split(".")))


def cycle_version(value: object, label: str) -> tuple[int, int]:
    # Old Ruby series have three parts, such as 2.0.0.
    return version(value, f"{label} cycle")[:2]


def support_ending_soon(entry: dict, today: dt.date, label: str) -> bool:
    eol = entry.get("eol")
    if eol is False or eol is None:
        return False
    if eol is True:
        return True
    if not isinstance(eol, str):
        raise CheckError(f"{label} の eol が不正です")
    try:
        return (dt.date.fromisoformat(eol) - today).days <= 365
    except ValueError as exc:
        raise CheckError(f"{label} の eol 日付が不正です: {eol}") from exc


def read_current(root: Path) -> dict[str, tuple[int, ...]]:
    try:
        docker = (root / "Dockerfile").read_text()
        dev_docker = (root / "docker/dev/Dockerfile").read_text()
        gemfile = (root / "Gemfile").read_text()
        lock = (root / "Gemfile.lock").read_text()
    except OSError as exc:
        raise CheckError(f"版のファイルを読めません: {exc}") from exc
    image = r"^FROM ruby:(\d+\.\d+\.\d+)-[^\s]+"
    ruby_match = re.search(image, docker, re.MULTILINE)
    dev_match = re.search(image, dev_docker, re.MULTILINE)
    gem_ruby = re.search(r'^ruby ["\'](?:~> )?(\d+\.\d+\.\d+)["\']', gemfile, re.MULTILINE)
    rails_match = re.search(r"^    rails \((\d+(?:\.\d+){2,3})[^)]*\)", lock, re.MULTILINE)
    if not ruby_match or not dev_match or not gem_ruby:
        raise CheckError("Dockerfile または Gemfile の Ruby 版を読めません")
    if len(set(re.findall(image, docker + "\n" + dev_docker, re.MULTILINE))) != 1:
        raise CheckError("Dockerfile と docker/dev/Dockerfile の Ruby 版が一致しません")
    if not rails_match:
        raise CheckError("Gemfile.lock の Rails 版を読めません")
    return {"ruby": version(ruby_match.group(1), "Dockerfile"), "rails": version(rails_match.group(1), "Gemfile.lock")}


def run(root: Path, today: dt.date, data_dir: Path | None) -> str:
    current = read_current(root)
    datasets = {name: fetch(name, data_dir) for name in URLS}
    entries = {}
    for name, data in datasets.items():
        series = current[name][:2]
        entry = next((item for item in data if cycle_version(item.get("cycle"), name) == series), None)
        if entry is None:
            raise CheckError(f"{name} {series[0]}.{series[1]} 系列が一覧にありません")
        entries[name] = entry

    lines = []
    labels = {"ruby": "Ruby", "rails": "Rails"}
    for name in URLS:
        label = labels[name]
        current_version = current[name]
        entry = entries[name]
        if support_ending_soon(entry, today, label):
            eol = entry.get("eol")
            ended = eol is True or (isinstance(eol, str) and dt.date.fromisoformat(eol) < today)
            when = "サポート終了済み" if ended else f"サポート終了日 `{eol}`"
            lines.append(f"- {label} `{'.'.join(map(str, current_version))}`: {when}。")
        later = []
        for item in datasets[name]:
            series = cycle_version(item.get("cycle"), label)
            if series <= current_version[:2]:
                continue
            latest = version(item.get("latest"), f"{label} latest")
            if latest[:2] != series or len(latest) < 3 or latest[2] < 1:
                continue
            later.append((series, latest))
        if later:
            series, latest = max(later, key=lambda pair: pair[0])
            lines.append(
                f"- {label}: 現在の `{'.'.join(map(str, current_version))}` から新しい安定系列 "
                f"`{'.'.join(map(str, series))}`（`{'.'.join(map(str, latest))}`）を確認（{FILES[name]}）。"
            )
    return "" if not lines else "## Ruby / Rails の更新確認\n\n" + "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--today", type=dt.date.fromisoformat)
    parser.add_argument("--data-dir", type=Path)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    try:
        body = run(args.root, args.today or dt.datetime.now(dt.timezone.utc).date(), args.data_dir)
    except (CheckError, OSError, ValueError) as exc:
        print(f"check_versions: {exc}", file=sys.stderr)
        return 1
    if body:
        sys.stdout.write(body)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
