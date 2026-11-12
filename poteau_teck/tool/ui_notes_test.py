"""Test UI : ajout et suppression d'une note."""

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
        page.keyboard.type("1234")
        page.keyboard.press("Enter")
        page.wait_for_timeout(2500)
        enable_semantics(page)

        page.mouse.click(28, 30)
        page.wait_for_timeout(700)
        page.get_by_text("Notes", exact=True).first.click()
        page.wait_for_timeout(1400)
        shot(page, "84_notes_before.png")

        # Le champ de saisie n'existe dans le DOM qu'une fois focalisé :
        # clic sur la zone du champ (carte « Nouvelle note »).
        page.mouse.click(200, 200)
        page.wait_for_timeout(500)
        page.keyboard.type("Rappeler la Sté Bâti Plus pour les planches.")
        page.wait_for_timeout(300)
        shot(page, "85_notes_filled.png")
        page.get_by_role("button", name="Ajouter").click()
        page.wait_for_timeout(1500)
        shot(page, "86_notes_added.png")
        print("NOTE VISIBLE:", page.get_by_text(
            "Rappeler la Sté Bâti Plus pour les planches.",
            exact=False,
        ).count())

        page.get_by_role("button", name="Supprimer").first.click()
        page.wait_for_timeout(800)
        shot(page, "87_notes_delete_dialog.png")
        page.get_by_role("button", name="Supprimer", exact=True).last.click()
        page.wait_for_timeout(1400)
        shot(page, "88_notes_deleted.png")

        print("--- ERRORS ---")
        for error in errors:
            print(error)

        browser.close()


if __name__ == "__main__":
    main()
