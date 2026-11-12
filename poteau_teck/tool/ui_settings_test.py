"""Test UI : thème, codes d'accès, notes, clients.

Exécution : python tool/ui_settings_test.py
"""

import sys
from pathlib import Path

from playwright.sync_api import Page, sync_playwright

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "screens"
BASE = "http://127.0.0.1:8080"


def shot(page: Page, name: str, delay=500):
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


def open_drawer(page: Page):
    page.mouse.click(28, 30)
    page.wait_for_timeout(700)


def go(page: Page, label: str):
    open_drawer(page)
    page.get_by_text(label, exact=True).first.click()
    page.wait_for_timeout(1300)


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
        page.keyboard.type("1234")
        page.keyboard.press("Enter")
        page.wait_for_timeout(2500)
        enable_semantics(page)

        go(page, "Paramètres")
        shot(page, "50_settings_top.png")

        page.mouse.move(200, 650)
        page.mouse.wheel(0, 1500)
        page.wait_for_timeout(1000)
        shot(page, "51_settings_theme.png")
        print("LABELS THÈME:", [
            x for x in page.evaluate(
                """() => [...document.querySelectorAll('flt-semantics')]
                    .map(n => (n.textContent || '').trim())
                    .filter(t => t === 'Sombre' || t === 'Clair' || t === 'Système')"""
            )
        ])

        page.get_by_text("Sombre", exact=True).first.click()
        page.wait_for_timeout(1500)
        shot(page, "52_settings_dark.png")

        go(page, "Accueil")
        shot(page, "53_home_dark.png")

        go(page, "Paramètres")
        page.mouse.move(200, 650)
        page.mouse.wheel(0, 1500)
        page.wait_for_timeout(800)
        page.get_by_text("Clair", exact=True).first.click()
        page.wait_for_timeout(1200)
        shot(page, "54_settings_light_again.png")

        page.mouse.wheel(0, 700)
        page.wait_for_timeout(900)
        shot(page, "55_settings_bottom.png")
        page.get_by_text("Codes d'accès", exact=False).first.click()
        page.wait_for_timeout(1200)
        shot(page, "56_access_codes.png")

        page.get_by_role("button", name="Modifier").first.click()
        page.wait_for_timeout(800)
        shot(page, "57_code_dialog.png")
        page.get_by_role("button", name="Annuler").click()
        page.wait_for_timeout(600)
        page.mouse.click(28, 30)
        page.wait_for_timeout(1000)

        go(page, "Clients")
        shot(page, "58_clients_empty.png")
        page.get_by_role("button", name="Créer un client").click()
        page.wait_for_timeout(900)
        page.keyboard.type("Sté Bâti Plus")
        page.keyboard.press("Tab")
        page.keyboard.type("0197000029")
        page.wait_for_timeout(400)
        shot(page, "59_client_filled.png")
        page.get_by_role("button", name="Créer le client").click()
        page.wait_for_timeout(1400)
        shot(page, "60_clients_filled.png")

        go(page, "Notes")
        shot(page, "61_notes_empty.png")
        note = page.locator('input[aria-label="Écrire une note…"]').first
        note.click()
        page.keyboard.type("Rappeler la Sté Bâti Plus pour les planches.")
        page.get_by_role("button", name="Ajouter").click()
        page.wait_for_timeout(1400)
        shot(page, "62_notes_filled.png")

        print("--- ERRORS ---")
        for error in errors:
            print(error)

        browser.close()


if __name__ == "__main__":
    main()
