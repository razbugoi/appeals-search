"""Pytest configuration and shared fixtures"""

import pytest
import os
from dotenv import load_dotenv

# Load test environment variables
load_dotenv(".env.test", override=True)


@pytest.fixture(scope="session")
def test_database_url():
    """Test database URL"""
    return os.getenv(
        "TEST_DATABASE_URL",
        "postgresql://appeals_user:appeals_password@localhost:5432/appeals_search_test",
    )


@pytest.fixture(scope="session")
def test_config():
    """Test configuration"""
    return {
        "embedding_model": "BAAI/bge-base-en-v1.5",
        "embedding_dimensions": 768,
        "chunk_min_tokens": 200,
        "chunk_max_tokens": 500,
        "chunk_overlap_tokens": 50,
        "rrf_alpha": 0.6,
    }


@pytest.fixture
def sample_markdown():
    """Sample Markdown content for testing"""
    return """# Appeal Decision

## Site and Surroundings

The appeal site is located in a residential area.

## Main Issues

The main issues are:
1. Effect on character and appearance
2. Impact on living conditions

## Reasons

The proposed development would be acceptable.
"""


@pytest.fixture
def sample_chunk():
    """Sample chunk for testing"""
    return {
        "chunk_id": "test-chunk-1",
        "case_number": "APP/X1234/Y/12/3456789",
        "text": "The proposed development would be acceptable.",
        "page_number": 1,
        "paragraph_number": 3,
        "section_heading": "Reasons",
        "token_count": 8,
    }
