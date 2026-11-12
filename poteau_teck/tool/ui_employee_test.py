"""Test UI : rôle employé, menus masqués et garde des routes propriétaire."""

import sys
from pathlib import Path

from playwright.sync_api import Page, sync_playwright

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "screens"
BASE = "http://127.0.0.1:8080"


def shot(page: Page, name: str, delay=700):
    page.wait_for_timeout(delay)
    page.screenshot(path=str(SHOTS / name))
    print("shot:", name)


def enable_semantics(page: Page):
    page.evaluate(
        """() => {
            const el = document.querySelector('flt-semantics-placeholder');
            if (el) {
                el.focus();
                el.dispatchEvent(new KeyboardEvent('keydown', {
                    key: 'Enter', code: 'Enter', keyCode: 13, bubbles: true
                }));
            }
        }"""
    )
    page.wait_for_timeout(700)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    with sync_playwright() as p:
        browser = p.chromium.launch(
            channel="chrome",
            headless=True,
            args=["--enable-unsafe-swiftshader"],
        )
        page = browser.new_page(viewport={"width": 412, "height": 915})
        errors = []
        page.on("pageerror", lambda exc: errors.append(f"pageerror: {exc}"))
        page.goto(BASE, wait_until="load", timeout=120000)
        page.wait_for_timeout(7000)
        page.keyboard.type("5678")
        page.keyboard.press("Enter")
        page.wait_for_timeout(2500)
        enable_semantics(page)
        shot(page, "80_employee_home.png")
        print("URL:", page.url)
        print("TEXTE:", page.evaluate(
            """() => (document.querySelector('flt-semantics')?.parentElement?.textContent || '').slice(0, 400)"""
        ))

        page.mouse.click(28, 30)
        page.wait_for_timeout(800)
        shot(page, "81_employee_drawer.png")
        for label in ("Bilans", "Paramètres", "Matériels", "Clients"):
            print(label, "→", page.get_by_text(label, exact=True).count())

        # Fermer le tiroir
        page.mouse.click(390, 420)
        page.wait_for_timeout(700)

        # Tentative d'accès direct à une route propriétaire.
        page.evaluate("window.location.hash = '/settings'")
        page.wait_for_timeout(1800)
        print("URL après /settings :", page.url)
        shot(page, "82_employee_settings_guard.png")

        # Matériels en lecture seule.
        page.mouse.click(28, 30)
        page.wait_for_timeout(700)
        page.get_by_text("Matériels", exact=True).first.click()
        page.wait_for_timeout(1400)
        shot(page, "83_employee_materials.png")
        print("Notice lecture seule:", page.get_by_text(
            "Consultation seule. Seul le propriétaire peut modifier les matériels.",
            exact=False,
        ).count())

        print("--- ERRORS ---")
        for error in errors:
            print(error)

        browser.close()


if __name__ == "__main__":
    main()
