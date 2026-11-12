"""Test UI : devis -> facture, stock et bilans.

Exécution : python tool/ui_quote_test.py
"""

import sys
from pathlib import Path

from playwright.sync_api import Page, sync_playwright

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "screens"
BASE = "http://127.0.0.1:8080"


def shot(page: Page, name: str, delay=600):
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


def dump_labels(page: Page, limit=80):
    items = page.evaluate(
        """() => [...document.querySelectorAll('flt-semantics')]
            .map(n => (n.textContent || '').trim())
            .filter(t => t.length > 0)"""
    )
    for item in items[:limit]:
        print("-", item[:160])
    return items


def open_drawer(page: Page):
    page.mouse.click(28, 30)
    page.wait_for_timeout(700)


def go(page: Page, label: str):
    open_drawer(page)
    page.get_by_text(label, exact=True).first.click()
    page.wait_for_timeout(1400)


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

        # Un matériel pour vérifier le stock après conversion.
        page.get_by_role("button", name="Ajouter mes matériels").click()
        page.wait_for_timeout(1200)
        page.get_by_role("button", name="Ajouter un matériel").first.click()
        page.wait_for_timeout(900)
        page.keyboard.type("Chandelle 3,20 m")
        page.keyboard.press("Tab")
        page.keyboard.type("3,20 m / 3,40 m / 4,50 m")
        page.keyboard.press("Tab")
        page.keyboard.type("100")
        page.get_by_role("button", name="Ajouter", exact=True).click()
        page.wait_for_timeout(1200)

        # Nouveau devis
        page.get_by_role("button", name="Nouvelle location ou devis").click()
        page.wait_for_timeout(900)
        page.get_by_text("Nouveau devis", exact=False).first.click()
        page.wait_for_timeout(1500)
        shot(page, "70_quote_form.png")
        print("URL devis:", page.url)
        print("--- LABELS DEVIS ---")
        dump_labels(page)

        name = page.locator('input[aria-label="Particulier ou entreprise"]').first
        name.click()
        page.keyboard.type("Sté Bâti Plus")
        page.wait_for_timeout(300)

        page.mouse.move(200, 700)
        page.mouse.wheel(0, 800)
        page.wait_for_timeout(900)
        page.get_by_role("button", name="Ajouter une ligne").click()
        page.wait_for_timeout(900)
        page.get_by_text("Chandelle 3,20 m", exact=False).last.click()
        page.wait_for_timeout(900)
        shot(page, "71_quote_line_editor.png")

        # Quantité 10, prix/jour 5 000, 5 jours = 250 000 FCFA.
        page.mouse.click(92, 622)
        page.keyboard.press("Control+A")
        page.keyboard.type("10")
        page.wait_for_timeout(200)
        page.mouse.click(283, 622)
        page.keyboard.press("Control+A")
        page.keyboard.type("5000")
        page.wait_for_timeout(200)
        page.mouse.click(206, 712)
        page.keyboard.press("Control+A")
        page.keyboard.type("5")
        page.wait_for_timeout(500)
        shot(page, "72_quote_line_filled.png")
        page.get_by_role("button", name="Ajouter la ligne").click()
        page.wait_for_timeout(1200)

        page.get_by_role("button", name="Enregistrer").click()
        page.wait_for_timeout(3000)
        shot(page, "73_quote_detail.png")
        print("URL après enregistrement devis:", page.url)
        print("--- LABELS DEVIS DÉTAIL ---")
        dump_labels(page)

        page.get_by_role("button", name="Transformer en facture").click()
        page.wait_for_timeout(900)
        shot(page, "74_convert_dialog.png")
        page.get_by_role("button", name="Créer la facture").click()
        page.wait_for_timeout(3000)
        shot(page, "75_invoice_from_quote.png")
        print("URL facture issue du devis:", page.url)
        print("--- LABELS FACTURE ISSUE ---")
        dump_labels(page)

        # Retour au devis pour voir le bandeau de transformation.
        page.mouse.click(28, 30)
        page.wait_for_timeout(1200)
        shot(page, "76_quote_converted.png")

        # Stock après conversion.
        go(page, "Matériels")
        shot(page, "77_stock_after_quote.png")

        # Bilans : la facture compte, le devis non.
        go(page, "Bilans")
        shot(page, "78_bilans_after_quote.png")

        print("--- ERRORS ---")
        for error in errors:
            print(error)

        browser.close()


if __name__ == "__main__":
    main()
