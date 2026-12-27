# Contributing to `blooddotdemo`

Thank you for your interest in contributing to `blood.demo`!

## Development Setup

1. Install [Blood `0.0.23`](https://github.com/anomalyco/blood/releases) and Clang 16+.
2. Clone the repository and activate the universal pre-push hook:
   ```sh
   git config core.hooksPath .githooks
   ```
3. Run the verification suite:
   ```sh
   blood check
   blood lint
   blood test
   ```

## Guidelines

- Read [AGENTS.md](AGENTS.md) and [ARCHITECTURE.md](ARCHITECTURE.md) before making architectural changes.
- Keep PRs small, focused, and deterministic — every new engine capability needs unit tests in sibling `*_tests.blood` files.
- Ensure `blood lint` passes with zero warnings (`blood-lint.json` enforces lexicon hygiene).
- Respect the strict layered DAG and keep non-test modules concise (`<= 600` LOC).
- Follow our [Code of Conduct](CODE_OF_CONDUCT.md) and [Security Policy](SECURITY.md).
