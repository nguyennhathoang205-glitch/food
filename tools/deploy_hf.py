"""Deploy clean backend files to Hugging Face Spaces (Docker SDK).

Usage:
  python tools/deploy_hf.py
  python tools/deploy_hf.py --space quangdadada/foodscan-api
  python tools/deploy_hf.py --dry-run
"""

from __future__ import annotations

import argparse
import fnmatch
import os
from pathlib import Path
from dotenv import load_dotenv
from huggingface_hub import HfApi

ROOT_DIR = Path(__file__).resolve().parent.parent
BACKEND_DIR = ROOT_DIR / "backend"
DEFAULT_SPACE_ID = "quangdadada/foodscan-api"

IGNORE_PATTERNS = [
    ".env",
    ".env.*",
    ".env.example*",
    ".auth_secret",
    "users.json",
    "health_profiles.json",
    "water_log.json",
    "exercise_logs.json",
    "weight_logs.json",
    "meal_thumbs.json",
    "app_patch_gemini.txt",
    "__pycache__",
    "__pycache__/**",
    ".pytest_cache",
    ".pytest_cache/**",
    "*.pyc",
    "*.pyo",
    "*.cache",
    "dataset",
    "dataset/**",
    "dataset_fruit",
    "dataset_fruit/**",
    "fruit_dataset",
    "fruit_dataset/**",
    "feedback_data",
    "feedback_data/**",
    "report_figures",
    "report_figures/**",
    "runs*",
    "runs*/**",
    "venv",
    "venv/**",
    ".venv",
    ".venv/**",
]


def _is_ignored(rel_posix: str) -> bool:
    parts = rel_posix.split("/")
    for pat in IGNORE_PATTERNS:
        if fnmatch.fnmatch(rel_posix, pat) or fnmatch.fnmatch(parts[0], pat):
            return True
        if pat.endswith("/**") and parts[0] == pat[:-3]:
            return True
    return False


def _load_hf_token() -> str | None:
    home_env = Path.home() / ".env"
    if home_env.exists():
        load_dotenv(home_env, override=False)
    backend_env = BACKEND_DIR / ".env"
    if backend_env.exists():
        load_dotenv(backend_env, override=False)
    tok = (os.environ.get("HF_TOKEN") or os.environ.get("HUGGINGFACE_TOKEN") or "").strip()
    return tok or None


def main() -> int:
    parser = argparse.ArgumentParser(description="Upload backend/ to Hugging Face Space.")
    parser.add_argument("--space", default=DEFAULT_SPACE_ID, help="Hugging Face Space ID (owner/name)")
    parser.add_argument("--dry-run", action="store_true", help="List files to upload without pushing")
    args = parser.parse_args()

    files_to_upload: list[str] = []
    for p in sorted(BACKEND_DIR.rglob("*")):
        if p.is_dir():
            continue
        rel = p.relative_to(BACKEND_DIR).as_posix()
        if _is_ignored(rel):
            continue
        files_to_upload.append(rel)

    print(f"Target Space : {args.space}")
    print(f"Backend path : {BACKEND_DIR}")
    print(f"Files staged : {len(files_to_upload)} files")
    for f in files_to_upload:
        size_kb = (BACKEND_DIR / f).stat().st_size / 1024.0
        print(f"  - {f} ({size_kb:,.1f} KB)")

    if args.dry_run:
        print("\n[DRY RUN] Khong upload. Bo co --dry-run de day len Hugging Face.")
        return 0

    token = _load_hf_token()
    api = HfApi(token=token)
    me = api.whoami()
    print(f"\nDang nhap Hugging Face voi tai khoan: {me.get('name')}")

    commit_info = api.upload_folder(
        folder_path=str(BACKEND_DIR),
        repo_id=args.space,
        repo_type="space",
        ignore_patterns=IGNORE_PATTERNS,
        commit_message="Deploy updated FoodScan AI backend (itemized nutrition, OAuth, Gemini fallback)",
    )
    print("\nUpload thanh cong!")
    print(f"Commit URL : {commit_info.commit_url}")
    print(f"Space UI   : https://huggingface.co/spaces/{args.space}")
    slug = args.space.replace("/", "-").lower()
    print(f"API URL    : https://{slug}.hf.space")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

