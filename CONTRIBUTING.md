# Contributing to Appeals Semantic Search

Thank you for your interest in contributing to the Appeals Semantic Search System!

## Development Setup

1. Fork the repository
2. Clone your fork: `git clone <your-fork-url>`
3. Run setup: `./setup.sh` or `make setup`
4. Create a branch: `git checkout -b feature/your-feature-name`

## Code Style

We follow Python best practices:

- **Formatting**: Black (line length 88)
- **Import sorting**: isort
- **Linting**: flake8
- **Type checking**: mypy

Run formatters and linters:
```bash
make format
make lint
```

## Testing

All new features must include tests:

- **Unit tests**: Test individual functions and classes
- **Integration tests**: Test component interactions
- **Evaluation tests**: Test retrieval quality metrics

Run tests:
```bash
make test           # All tests
make test-unit      # Unit tests only
make coverage       # With coverage report
```

## Commit Conventions

Use conventional commits:

- `feat:` New feature
- `fix:` Bug fix
- `docs:` Documentation changes
- `test:` Test additions or changes
- `refactor:` Code refactoring
- `chore:` Maintenance tasks

Example: `feat: add multi-query expansion to search engine`

## Pull Request Process

1. Update tests for your changes
2. Run `make format` and `make lint`
3. Ensure all tests pass: `make test`
4. Update documentation if needed
5. Create a pull request with a clear description

## Code Review

All submissions require review. We'll provide feedback and may request changes.

## Questions?

Open an issue for questions or discussions.
