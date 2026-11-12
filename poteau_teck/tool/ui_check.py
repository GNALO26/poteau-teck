"""Contrôle visuel automatisé de l'application web.

Exécution : python tool/ui_check.py
Nécessite Playwright et Google Chrome.
"""

import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "screens"
SHOTS.mkdir(exist_ok=True)


def enable_semantics(page):
    try:
        placeholder = page.locator("flt-semantics-placeholder")
        if placeholder.count():
            placeholder.first.click(force=True, timeout=3000)
            page.wait_for_timeout(500)
    except Exception as exc:  # noqa: BLE001
        print("semantics:", exc)


def dump_semantics(page):
    labels = page.evaluate(
        """() => {
            const nodes = [...document.querySelectorAll('flt-semantics, [role]')];
            return nodes.slice(0, 80).map(n => ({
                tag: n.tagName,
                role: n.getAttribute('role'),
                label: n.getAttribute('aria-label'),
                text: (n.textContent || '').trim().slice(0, 80)
            })).filter(x => x.label || x.text || x.role);
        }"""
    )
    for item in labels:
        print(item)


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(
            channel="chrome",
            headless=True,
            args=[
                "--enable-unsafe-swiftshader",
                "--disable-web-security",
                "--no-sandbox",
            ],
        )
        page = browser.new_page(
            viewport={"width": 412, "height": 915},
            device_scale_factor=1,
        )
        errors = []
        page.on("console", lambda msg: errors.append(f"console {msg.type}: {msg.text}")
                if msg.type in ("error", "warning") else None)
        page.on("pageerror", lambda exc: errors.append(f"pageerror: {exc}"))

        page.goto("http://127.0.0.1:8080", wait_until="load", timeout=120000)
        page.wait_for_timeout(9000)
        page.screenshot(path=str(SHOTS / "01_login.png"))

        enable_semantics(page)
        page.wait_for_timeout(800)
        page.screenshot(path=str(SHOTS / "02_login_semantics.png"))

        print("TITLE:", page.title())
        print("URL:", page.url)
        print("CANVAS:", page.locator("canvas").count())
        print("--- SEMANTICS ---")
        dump_semantics(page)
        print("--- ERRORS ---")
        for error in errors:
            print(error)

        browser.close()
        return 0


if __name__ == "__main__":
    sys.exit(main())
