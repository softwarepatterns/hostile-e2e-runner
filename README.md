# hostile-e2e-runner

**Sealed-application e2e client image** for agents and CI.

It exercises a **shipped binary** (and hosted surfaces that binary depends on)
from the **outside**. It never mounts or imports product source. The name is
the policy: the runner is **hostile** to the implementation — a black-box
client, not a friend with a debugger.

**Preferred estate image:** all product sealed-application suites should target
this runner so agents reach for one allowlisted toolkit (pytest, httpx,
**Playwright/Chromium**).

## Why it exists

| Pressure | Failure mode | This image |
|---|---|---|
| Agents ignore “don’t import the server” | In-process tests call internals and pass while the process is wrong | **Python only** — no cargo, no crates, no apps tree |
| Tests coupled to compile | Every test edit rebuilds the SUT | **Suites stay outside** — volume/bind the product’s `e2e/` tree |
| Default product paths need a user-agent | Device consent / hosted login cannot be proven with HTTP alone | **Playwright + Chromium** preinstalled |
| Ad hoc `pip install` in CI | Drift, non-reproducible agents | **Allowlist only** (`requirements.txt`) |

**Product value:** unfakeable, outside-in proof that the **shippable process**
(and its real user-agent legs) behave, with tests cheap to change and
structurally unable to reach into the implementation language.

## Contract (non-negotiable)

1. **SUT is a process** (shipped CLI binary and/or production server image),
   not a library under test in-process.
2. **Contact is from outside:** HTTP to APIs **and/or** a browser user-agent
   (Playwright) against **hosted** URLs the product actually uses (e.g. OAuth
   device verification pages). No `docker exec` into the SUT as the default
   test API.
3. **Suites are not baked into this image.** Mount or copy the product’s test
   tree at run time (prefer a **volume** for fast iteration).
4. **Never mount product source** (`apps/`, `crates/`, `src/` meant for build)
   into this container as the normal path.
5. **Tooling is an allowlist** (`requirements.txt`). Suites do not `pip install`
   ad hoc at runtime. Do not add a second browser stack (Selenium, etc.) in
   product suites — use Playwright.

## Agent guidance

| Need | Use |
|------|-----|
| Call an HTTP API / health / OpenAPI | **httpx** (or schemathesis) |
| Complete a **user-agent** leg (device approve, hosted login) | **Playwright** (Chromium, headless in CI) |
| Drive a shipped CLI | subprocess the binary mounted into the container |
| Import product Rust/TS | **Forbidden** |

## Image

```text
forgejo.softwarepatterns.com/softwarepatterns/hostile-e2e-runner:latest
```

**Multi-arch OCI index:** `linux/amd64` + `linux/arm64`. `docker pull` resolves
the host arch. Also tagged `:<7-char-sha>` on every main push, and `:vX.Y.Z` on
a version tag. **Pin a digest or version tag in product CI** when Playwright
or deps change.

Browsers live under `PLAYWRIGHT_BROWSERS_PATH=/ms-playwright` (set in the
image).

### Build locally

```bash
docker build -t hostile-e2e-runner:local .
# optional multi-arch (needs buildx + binfmt):
# docker buildx build --platform linux/amd64,linux/arm64 -t hostile-e2e-runner:local --load .
```

Expect a **larger** image than the old httpx-only slim client (Chromium).

### Publish (OCI)

Same credential shape as `ironspecs/rust-builder`:

| Where | How |
|---|---|
| **CI** | Action secret `SOPS_AGE_KEY` decrypts committed `.env.enc` → `FORGEJO_PACKAGES_PAT`. Native smoke (includes Chromium launch), then `buildx --platform linux/amd64,linux/arm64 --push`. |
| **Laptop** | `sops -d … .env.enc > .env`. Local single-arch build for dev. |

### What’s inside

| Tool | Role |
|---|---|
| pytest | Suite runner |
| httpx | HTTP client |
| **playwright** | Browser user-agent (Chromium preinstalled) |
| pytest-playwright | Optional pytest fixtures for Playwright |
| schemathesis | OpenAPI property / negative testing |
| cryptography | JWT and crypto helpers in black-box tests |

Default working directory: `/e2e`. Default command: `pytest -q`.

## How a product uses it

```text
┌──────────────────────────────────────┐
│  shipped binary / live or compose AS │
└──────────────────▲───────────────────┘
                   │ HTTP and/or browser
┌──────────────────┴───────────────────┐
│  hostile-e2e-runner                  │
│  -v ./e2e:/e2e:ro                    │
│  -v ./am:/usr/local/bin/am:ro        │
│  pytest -q <suite>                   │
└──────────────────────────────────────┘
```

Example (CLI binary + suites as volumes):

```bash
docker build -t hostile-e2e-runner:local .

docker run --rm \
  -v "$PWD/e2e:/e2e:ro" \
  -v /path/to/am:/usr/local/bin/am:ro \
  -e HOME=/home/e2e \
  -e AM_BIN=/usr/local/bin/am \
  -w /e2e \
  hostile-e2e-runner:local \
  pytest -q am
```

Example (Playwright against a public URL from a suite):

```python
from playwright.sync_api import sync_playwright

def test_device_page_loads():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page()
        page.goto("https://example.com/")  # product: real verification_uri
        browser.close()
```

**Prefer volume mounts** for the suite tree so editing a test does not rebuild
this image. Rebuilding the runner is only for allowlist/tooling changes.

## What this image is not

- Not a place to compile Rust or run `cargo test`
- Not a substitute for unit or hermetic module tests
- Not a grab-bag of every product’s fixtures (those live in each product’s
  `e2e/` tree)
- Not permission to `docker exec` into the server as the default “test API”
- Not a license to scrape arbitrary sites; browser use is for **product**
  user-agent paths under test

## Strategy others can copy

1. **Define sealed application** as: production binary + real deps + external
   client (HTTP and, when needed, real user-agent).
2. **Pick a client language that cannot import the SUT** (here, Python vs Rust).
3. **Keep suites outside the runner image** so iteration is cheap.
4. **One shared runner image** with an allowlisted toolkit agents always use.
5. **Name the runner so the stance cannot be ignored** (`hostile-…`).

## License

MIT — see [LICENSE](LICENSE).
