# hostile-e2e-runner — sealed-application client runtime.
#
# Python client for black-box e2e: HTTP (httpx) + browser user-agent
# (Playwright/Chromium). Suites are mounted at runtime (volume preferred).
# Never bake product source or product e2e trees into this image.
#
# Multi-arch OK (linux/amd64 + linux/arm64 via buildx/QEMU). Unlike
# rust-builder / services-rs server images, this is not a ship binary and
# does not hit aws-lc-rs — pip wheels cover both arches; Chromium is
# installed per-arch in the image build.
FROM python:3.12-slim-bookworm

LABEL org.opencontainers.image.title="hostile-e2e-runner" \
      org.opencontainers.image.description="Sealed-application e2e client: pytest, httpx, Playwright Chromium; network/user-agent only; no product source." \
      org.opencontainers.image.source="https://forgejo.softwarepatterns.com/softwarepatterns/hostile-e2e-runner" \
      org.opencontainers.image.licenses="MIT"

WORKDIR /e2e

# Fixed browser path so suites and docs share one location.
ENV PLAYWRIGHT_BROWSERS_PATH=/ms-playwright \
    PIP_PROGRESS_BAR=off \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    # CI/headless defaults; products may override.
    PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=0

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt \
    && playwright install-deps chromium \
    && playwright install chromium \
    && rm -rf /var/lib/apt/lists/* /root/.cache

# Suites come from the product repo via -v …:/e2e (or equivalent).
CMD ["pytest", "-q"]
