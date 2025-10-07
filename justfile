# Run all quality checks (format, lint, test)
check:
    cargo fmt --check
    cargo clippy --all-targets --all-features -- -D warnings
    cargo test

# Fix formatting and clippy issues
fix:
    cargo fmt
    cargo clippy --fix --all-targets --all-features --allow-dirty

# Run tests
test:
    cargo test

# Run tests with output
test-verbose:
    cargo test -- --nocapture

# Run integration tests only
test-integration:
    cargo test --test integration_test

# Build debug version
build:
    cargo build

# Build release version
build-release:
    cargo build --release

# Run clippy
lint:
    cargo clippy --all-targets --all-features -- -D warnings

# Check code formatting
fmt-check:
    cargo fmt --check

# Format code
fmt:
    cargo fmt

# Run the server with README.md
run:
    cargo run -- README.md

# Clean build artifacts
clean:
    cargo clean

# Full CI check (same as GitHub Actions)
ci: fmt-check lint test build-release
    @echo "✓ All CI checks passed!"
