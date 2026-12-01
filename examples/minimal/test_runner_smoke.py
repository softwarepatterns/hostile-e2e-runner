"""Smoke: the hostile runner image has its allowlisted tools."""

from __future__ import annotations


def test_pytest_runs() -> None:
    assert True


def test_httpx_importable() -> None:
    import httpx

    assert httpx.__version__


def test_playwright_importable() -> None:
    from importlib.metadata import version

    # Package has no module __version__; metadata is the honest check.
    assert version("playwright")


def test_playwright_chromium_launches_headless() -> None:
    """Chromium must be preinstalled in the image (no runtime download)."""
    from playwright.sync_api import sync_playwright

    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page()
        page.goto("about:blank")
        assert page.url.startswith("about:")
        browser.close()
