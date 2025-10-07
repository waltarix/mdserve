# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

mdserve is a fast markdown preview server with live reload and theme support. Built with Rust and Axum, it compiles to a single statically-linked executable with no external dependencies. The server watches a markdown file and automatically reloads connected browsers via WebSocket when the file changes.

## Development Commands

### Build and Test
```bash
# Development build
cargo build

# Production build (optimized, stripped)
cargo build --release

# Run all tests
cargo test

# Run integration tests only
cargo test --test integration_test

# Run with specific markdown file
cargo run -- README.md

# Run on custom port
cargo run -- README.md --port 8080
```

### Linting and Formatting

```bash
# Lint code with clippy (enforce all warnings as required by CI)
cargo clippy --all-targets --all-features -- -D warnings

# Fix clippy warnings automatically (when possible)
cargo clippy --fix --all-targets --all-features --allow-dirty

# Check code formatting
cargo fmt --check

# Auto-format code
cargo fmt
```

**Using justfile (recommended):**

The project includes a `justfile` for common development tasks:

```bash
# Run all quality checks (format, lint, test)
just check

# Fix formatting and clippy issues automatically
just fix

# Run full CI checks locally
just ci

# Other commands: just --list
```

### Nix Users
```bash
# Enter development shell
nix develop

# Build with Nix
nix build
```

## Architecture

### Module Structure
- **src/main.rs**: CLI entry point using clap for argument parsing
- **src/lib.rs**: Library interface exposing core functionality for tests
- **src/app.rs**: Core application logic (WebSocket, routing, file watching)

### Key Components

#### MarkdownState (src/app.rs)
Central state structure managing:
- `file_path`: Markdown file being served
- `base_dir`: Canonicalized directory for resolving relative paths (images)
- `last_modified`: File timestamp for change detection
- `cached_html`: Pre-rendered HTML to avoid re-parsing on every request
- `change_tx`: Broadcast channel for notifying WebSocket clients of changes

Wrapped in `Arc<Mutex<>>` for shared async access across handlers.

#### Live Reload System
1. **File Watcher**: Uses `notify` crate to watch parent directory (handles atomic writes)
2. **Event Processing**: Spawned async task filters events for target file
3. **Broadcast Channel**: On file change, `MarkdownState::refresh_if_needed()` sends `ServerMessage::Reload`
4. **WebSocket Handlers**: Each connected client receives reload signal and triggers `window.location.reload()`

#### Template System (template.html)
HTML template with two placeholders:
- `{CONTENT}`: Replaced with rendered markdown HTML
- `<!-- {MERMAID_ASSETS} -->`: Conditionally replaced with mermaid script tag

**Mermaid Detection**: Checks for `class="language-mermaid"` in rendered HTML. If found, injects `<script src="/mermaid.min.js"></script>` to enable diagram rendering.

**Syntax Highlighting**: Uses `syntect` crate (v5.3+) with `syntect-assets` (Rust-native, TextMate grammar-based, themes from bat) to highlight code blocks server-side with Monokai Extended theme. Processes `<pre><code class="language-*">` blocks after markdown rendering and replaces them with styled HTML containing inline CSS.

### Routes
- `GET /`: Rendered HTML with live reload WebSocket connection
- `GET /raw`: Raw markdown content
- `GET /ws`: WebSocket endpoint for live reload
- `GET /mermaid.min.js`: Serves embedded mermaid.js with ETag caching
- `GET /*path`: Static file serving (images only, security enforced)

### Syntax Highlighting System

Uses **syntect** (v5.3+) with **syntect-assets** (v0.23.6) for server-side syntax highlighting:

**Architecture:**
1. `MarkdownState::apply_syntax_highlighting()` processes HTML after markdown rendering
2. Regex matches `<pre><code class="language-{lang}">` blocks
3. `HighlightingAssets::from_binary()` loads syntax definitions and themes from bat
4. Supports 40+ language definitions (Rust, Python, JS, Go, etc.) with enhanced syntax
5. `highlighted_html_for_string()` generates HTML with inline CSS styles
6. Replaces original code block with highlighted version

**Theme:**
- Fixed theme: **Monokai Extended** (bat's default theme, widely recognized)
- Independent of page theme (light/dark/catppuccin)
- Inline styles ensure consistent appearance
- Other available themes: Dracula, Nord, GitHub, OneHalfDark, Solarized, etc.

**Dependencies:**
- `syntect = "5.3"`: Core syntax highlighting engine
- `syntect-assets = "0.23.6"`: Pre-packaged themes and syntaxes from bat

**Performance:**
- Highlighting occurs once per file change (cached in `MarkdownState`)
- No client-side JavaScript required
- Increased binary size: ~3-4MB (includes syntect + syntect-assets + language definitions + themes)

### Security Features
- **Path Canonicalization**: All file paths are canonicalized to prevent directory traversal
- **Image-Only Serving**: Static file endpoint only serves files with image extensions
- **Base Directory Check**: Ensures resolved paths remain within `base_dir`

## Testing

### Integration Tests (tests/integration_test.rs)
Uses `axum-test` crate for end-to-end testing.

**Key patterns**:
```rust
// Standard HTTP testing
let server = TestServer::new(router).unwrap();
let response = server.get("/").await;

// WebSocket testing (requires http_transport)
let server = TestServer::builder()
    .http_transport()
    .build(router)
    .unwrap();
let mut websocket = server.get_websocket("/ws").await.into_websocket().await;
```

**Test Coverage**:
- Basic markdown rendering and GFM features
- WebSocket connection and file change notifications
- Mermaid diagram detection and script injection
- Image serving and security (non-image file blocking)
- HTML passthrough support
- ETag caching for mermaid.min.js
- Syntax highlighting for multiple languages (Rust, Python, JavaScript, Go, TypeScript)
- Plain text code blocks and unknown language handling

### Test Fixtures
- Uses `tempfile::NamedTempFile` for creating test markdown files
- Uses `tempfile::tempdir()` for tests requiring multiple files (e.g., images)
- Always canonicalize paths in tests to match production behavior

## Theme System

Five built-in themes with CSS variables in template.html:
- light (default bright)
- dark (GitHub-inspired)
- catppuccin-latte (warm light)
- catppuccin-macchiato (medium contrast)
- catppuccin-mocha (dark and cozy, default)

Theme stored in browser localStorage and applied via `data-theme` attribute on `<html>` element. Early script in template prevents FOUC (flash of unstyled content).

## Release Configuration

Cargo.toml includes aggressive optimization:
- `strip = true`: Remove debug symbols
- `lto = true`: Link-time optimization
- `codegen-units = 1`: Single codegen unit for better optimization
- `panic = "abort"`: Smaller binary by removing unwind tables

These settings produce a small, fast single-file executable.
