#!/usr/bin/env python3
"""Validate project setup and structure"""

import os
import sys
from pathlib import Path


def check_directory_structure():
    """Check that all required directories exist"""
    required_dirs = [
        "backend",
        "backend/db",
        "backend/db/schema",
        "backend/ocr",
        "backend/chunking",
        "backend/embeddings",
        "backend/topics",
        "backend/search",
        "backend/batch",
        "backend/monitoring",
        "frontend",
        "frontend/app",
        "frontend/components",
        "frontend/lib",
        "scripts",
        "tests",
        "tests/unit",
        "tests/integration",
        "tests/evaluation",
        "docs",
    ]

    print("📁 Checking directory structure...")
    missing_dirs = []
    for dir_path in required_dirs:
        if not Path(dir_path).is_dir():
            missing_dirs.append(dir_path)
            print(f"  ❌ Missing: {dir_path}")
        else:
            print(f"  ✅ Found: {dir_path}")

    return len(missing_dirs) == 0


def check_required_files():
    """Check that all required files exist"""
    required_files = [
        "requirements.txt",
        "docker-compose.yml",
        ".env.example",
        ".gitignore",
        "Dockerfile",
        "README.md",
        "pytest.ini",
        "backend/main.py",
        "backend/__init__.py",
    ]

    print("\n📄 Checking required files...")
    missing_files = []
    for file_path in required_files:
        if not Path(file_path).is_file():
            missing_files.append(file_path)
            print(f"  ❌ Missing: {file_path}")
        else:
            print(f"  ✅ Found: {file_path}")

    return len(missing_files) == 0


def check_python_version():
    """Check Python version"""
    print("\n🐍 Checking Python version...")
    version = sys.version_info
    if version.major == 3 and version.minor >= 11:
        print(f"  ✅ Python {version.major}.{version.minor}.{version.micro}")
        return True
    else:
        print(f"  ❌ Python {version.major}.{version.minor}.{version.micro} (requires 3.11+)")
        return False


def check_git_init():
    """Check if Git repository is initialized"""
    print("\n📦 Checking Git repository...")
    if Path(".git").is_dir():
        print("  ✅ Git repository initialized")
        return True
    else:
        print("  ❌ Git repository not initialized")
        return False


def main():
    """Run all validation checks"""
    print("🔍 Validating Appeals Semantic Search project setup...\n")

    checks = [
        check_python_version(),
        check_directory_structure(),
        check_required_files(),
        check_git_init(),
    ]

    print("\n" + "=" * 60)
    if all(checks):
        print("✨ All validation checks passed!")
        print("=" * 60)
        print("\nNext steps:")
        print("1. Run: ./setup.sh (or make setup)")
        print("2. Edit .env with your configuration")
        print("3. Start PostgreSQL: docker-compose up -d postgres")
        print("4. Run migrations: python backend/db/migrations.py")
        print("5. Start backend: uvicorn backend.main:app --reload")
        return 0
    else:
        print("❌ Some validation checks failed!")
        print("=" * 60)
        return 1


if __name__ == "__main__":
    sys.exit(main())
