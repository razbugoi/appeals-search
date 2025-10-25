.PHONY: help setup install test lint format clean docker-up docker-down migrate run

help:
	@echo "Appeals Semantic Search - Available Commands"
	@echo ""
	@echo "Setup:"
	@echo "  make setup        - Run initial setup script"
	@echo "  make install      - Install Python dependencies"
	@echo ""
	@echo "Development:"
	@echo "  make run          - Start FastAPI backend"
	@echo "  make docker-up    - Start Docker services (PostgreSQL)"
	@echo "  make docker-down  - Stop Docker services"
	@echo "  make migrate      - Run database migrations"
	@echo ""
	@echo "Testing:"
	@echo "  make test         - Run all tests"
	@echo "  make test-unit    - Run unit tests only"
	@echo "  make test-int     - Run integration tests only"
	@echo "  make coverage     - Run tests with coverage report"
	@echo ""
	@echo "Code Quality:"
	@echo "  make lint         - Run linters (flake8, mypy)"
	@echo "  make format       - Format code (black, isort)"
	@echo ""
	@echo "Cleanup:"
	@echo "  make clean        - Remove generated files"

setup:
	@bash setup.sh

install:
	pip install -r requirements.txt

test:
	pytest

test-unit:
	pytest tests/unit/ -v

test-int:
	pytest tests/integration/ -v

coverage:
	pytest --cov=backend --cov-report=html --cov-report=term-missing

lint:
	flake8 backend/ scripts/ tests/
	mypy backend/ scripts/

format:
	black backend/ scripts/ tests/
	isort backend/ scripts/ tests/

docker-up:
	docker-compose up -d

docker-down:
	docker-compose down

migrate:
	python backend/db/migrations.py

run:
	uvicorn backend.main:app --reload --port 8000

clean:
	find . -type d -name "__pycache__" -exec rm -rf {} +
	find . -type f -name "*.pyc" -delete
	find . -type f -name "*.pyo" -delete
	find . -type d -name "*.egg-info" -exec rm -rf {} +
	find . -type d -name ".pytest_cache" -exec rm -rf {} +
	find . -type d -name ".mypy_cache" -exec rm -rf {} +
	rm -rf htmlcov/
	rm -rf .coverage
	rm -rf dist/
	rm -rf build/
