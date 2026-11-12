"""Parcours fonctionnel automatisé (web).

Exécution : python tool/ui_flow_test.py
Prérequis : serveur http sur http://127.0.0.1:8080 (build/web).
"""

import sys
from pathlib import Path

from playwright.sync_api import Page, sync_playwright

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "screens"
SHOTS.mkdir(exist_ok=True)
BASE = "http://127.0.0.1:8080"


def shot(page: Page, name: str, delay: int = 500):
    page.wait_for_timeout(delay)
    page.screenshot(path=str(SHOTS / name))
    print("shot:", name)


def enable_semantics(page: Page):
    try:
        page.evaluate(
            """() => {
                const el = document.querySelector('flt-semantics-placeholder');
                if (el) {
                    el.focus();
                    el.dispatchEvent(new KeyboardEvent('keydown', {
                        key: 'Enter', code: 'Enter', keyCode: 13, bubbles: true
                    }));
                    el.dispatchEvent(new KeyboardEvent('keyup', {
                        key: 'Enter', code: 'Enter', keyCode: 13, bubbles: true
                    }));
                }
            }"""
        )
        page.wait_for_timeout(700)
    except Exception as exc:  # noqa: BLE001
        print("semantics error:", exc)


def dump_labels(page: Page, limit=160):
    items = page.evaluate(
        """() => {
            const nodes = [...document.querySelectorAll('flt-semantics, [role]')];
            return nodes.map(n => ({
                role: n.getAttribute('role'),
                label: n.getAttribute('aria-label'),
                text: (n.textContent || '').trim().slice(0, 110)
            })).filter(x => x.label || x.text);
        }"""
    )
    for item in items[:limit]:
        print(item)
    return items


def add_material(page: Page, name: str, detail: str, qty: int):
    page.get_by_role("button", name="Ajouter un matériel").first.click()
    page.wait_for_timeout(900)
    # Le nom est auto-focus. Tab traverse détail puis quantité.
    page.keyboard.type(name)
    page.keyboard.press("Tab")
    if detail:
        page.keyboard.type(detail)
    page.keyboard.press("Tab")
    page.keyboard.type(str(qty))
    page.get_by_role("button", name="Ajouter", exact=True).click()
    page.wait_for_timeout(1200)
    print("matériel ajouté:", name)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    with sync_playwright() as p:
        browser = p.chromium.launch(
            channel="chrome",
            headless=True,
            args=["--enable-unsafe-swiftshader", "--disable-web-security"],
        )
        page = browser.new_page(
            viewport={"width": 412, "height": 915},
            device_scale_factor=1,
        )
        errors = []
        page.on(
            "console",
            lambda msg: errors.append(f"console {msg.type}: {msg.text}")
            if msg.type == "error"
            else None,
        )
        page.on("pageerror", lambda exc: errors.append(f"pageerror: {exc}"))
        page.on("requestfailed", lambda req: errors.append(
            f"requestfailed: {req.url} {req.failure}"))

        page.goto(BASE, wait_until="load", timeout=120000)
        page.wait_for_timeout(7000)
        page.keyboard.type("1234")
        page.keyboard.press("Enter")
        page.wait_for_timeout(2500)
        enable_semantics(page)
        print("URL après connexion:", page.url)

        page.get_by_role("button", name="Ajouter mes matériels").click()
        page.wait_for_timeout(1200)
        enable_semantics(page)

        add_material(page, "Chandelle 3,20 m", "3,20 m / 3,40 m / 4,50 m", 300)
        add_material(page, "Planche de 30 cm", "8 m = 150 planches de 30 cm", 400)
        add_material(page, "Tirant", "", 250)
        add_material(page, "Brouette", "", 20)
        shot(page, "10_materials_filled.png")

        page.get_by_role("button", name="Nouvelle location ou devis").click()
        page.wait_for_timeout(900)
        shot(page, "11_new_document_sheet.png")
        print("--- LABELS NOUVEAU DOC ---")
        dump_labels(page)

        page.get_by_text("Nouvelle location", exact=False).first.click()
        page.wait_for_timeout(1400)
        shot(page, "12_document_form.png")
        print("--- LABELS FORMULAIRE DOCUMENT ---")
        dump_labels(page)
        def type_field(label, text):
            field = page.locator(f'input[aria-label="{label}"]').first
            field.click()
            page.wait_for_timeout(200)
            page.keyboard.type(text)
            page.wait_for_timeout(250)

        type_field("Particulier ou entreprise", "Koffi Adjovi")
        type_field("Ex. Savè, Ouèdèmè", "Savè, Ouèdèmè")
        shot(page, "13_form_filled.png")

        page.mouse.move(200, 700)
        page.mouse.wheel(0, 700)
        page.wait_for_timeout(900)
        shot(page, "14_form_scrolled.png")
        print("--- LABELS APRÈS SCROLL ---")
        dump_labels(page)

        add = page.get_by_role("button", name="Ajouter une ligne")
        print("BOUTONS AJOUTER UNE LIGNE:", add.count())
        add.first.click()
        page.wait_for_timeout(1000)
        shot(page, "15_line_picker.png")
        print("--- LABELS SÉLECTION LIGNE ---")
        dump_labels(page)

        page.get_by_text("Chandelle 3,20 m", exact=False).last.click()
        page.wait_for_timeout(1000)
        shot(page, "16_line_editor.png")
        print("--- LABELS ÉDITEUR LIGNE ---")
        dump_labels(page)
        print("INPUTS ÉDITEUR:", page.evaluate(
            """() => [...document.querySelectorAll('input')].filter(e => e.getBoundingClientRect().width > 0).map(e => ({
                label: e.getAttribute('aria-label'), value: e.value,
                rect: e.getBoundingClientRect().toJSON()
            }))"""
        ))

        # Quantité, prix/jour, jours (coordonnées du formulaire visible)
        page.mouse.click(92, 622)
        page.keyboard.press("Control+A")
        page.keyboard.type("60")
        page.wait_for_timeout(250)
        page.mouse.click(283, 622)
        page.keyboard.press("Control+A")
        page.keyboard.type("150")
        page.wait_for_timeout(250)
        page.mouse.click(206, 712)
        page.keyboard.press("Control+A")
        page.keyboard.type("10")
        page.wait_for_timeout(400)
        shot(page, "17_line_filled.png")

        page.get_by_role("button", name="Ajouter la ligne").click()
        page.wait_for_timeout(1200)
        shot(page, "18_form_with_line.png")
        print("--- LABELS APRÈS LIGNE ---")
        dump_labels(page)

        page.mouse.move(200, 650)
        page.mouse.wheel(0, 600)
        page.wait_for_timeout(900)
        shot(page, "19_form_totals.png")
        zeros = page.locator('input[aria-label="0"]:visible')
        print("CHAMPS 0 VISIBLES:", zeros.count())
        for i in range(zeros.count()):
            print(i, zeros.nth(i).bounding_box())
        if zeros.count() >= 2:
            box = zeros.nth(1).bounding_box()
            if box:
                page.mouse.click(box["x"] + 40, box["y"] + box["height"] / 2)
                page.keyboard.press("Control+A")
                page.keyboard.type("20000")
                page.wait_for_timeout(400)
        shot(page, "20_form_caution.png")

        page.get_by_role("button", name="Enregistrer").click()
        page.wait_for_timeout(3000)
        shot(page, "21_document_detail.png", delay=100)
        print("URL APRÈS ENREGISTREMENT:", page.url)
        print("--- LABELS DÉTAIL ---")
        dump_labels(page)

        page.mouse.move(200, 700)
        page.mouse.wheel(0, 700)
        page.wait_for_timeout(900)
        shot(page, "22_detail_paper.png")

        page.get_by_text("PDF / Imprimer", exact=False).first.click()
        page.wait_for_timeout(7000)
        shot(page, "23_pdf_preview.png", delay=100)
        print("URL PDF:", page.url)
        print("--- LABELS PDF ---")
        dump_labels(page)

        page.get_by_role("button", name="Retour").click()
        page.wait_for_timeout(1500)

        page.get_by_role("button", name="Paiement").click()
        page.wait_for_timeout(900)
        shot(page, "24_payment_sheet.png")
        page.keyboard.type("50000")
        page.wait_for_timeout(400)
        shot(page, "25_payment_filled.png")
        page.get_by_role("button", name="Enregistrer le paiement").click()
        page.wait_for_timeout(2200)
        shot(page, "26_after_payment.png")
        print("--- LABELS APRÈS PAIEMENT ---")
        dump_labels(page)

        page.get_by_role("button", name="Retour").last.click()
        page.wait_for_timeout(900)
        shot(page, "27_return_sheet.png")
        page.get_by_role("button", name="Enregistrer le retour").click()
        page.wait_for_timeout(2200)
        shot(page, "28_after_return.png")
        print("--- LABELS APRÈS RETOUR ---")
        dump_labels(page)

        page.get_by_role("button", name="Paiement").click()
        page.wait_for_timeout(900)
        page.keyboard.type("40000")
        page.get_by_role("button", name="Enregistrer le paiement").click()
        page.wait_for_timeout(2200)
        shot(page, "29_paid_off.png")

        page.get_by_role("button", name="Fermer la facture").click()
        page.wait_for_timeout(800)
        shot(page, "30_close_dialog.png")
        page.get_by_role("button", name="Fermer", exact=True).click()
        page.wait_for_timeout(2500)
        shot(page, "31_closed.png")
        print("--- LABELS FERMÉE ---")
        dump_labels(page)

        page.mouse.move(200, 700)
        page.mouse.wheel(0, 700)
        page.wait_for_timeout(900)
        shot(page, "32_paper_returns.png")

        page.get_by_role("button", name="Plus d'actions").click()
        page.wait_for_timeout(700)
        shot(page, "33_actions_menu.png")
        page.get_by_text("Historique des modifications", exact=False).first.click()
        page.wait_for_timeout(1400)
        shot(page, "34_history.png")
        print("--- LABELS HISTORIQUE ---")
        dump_labels(page)

        page.mouse.click(28, 30)
        page.wait_for_timeout(900)
        page.mouse.click(28, 30)
        page.wait_for_timeout(1100)

        page.mouse.click(28, 30)
        page.wait_for_timeout(700)
        shot(page, "35_drawer.png")
        page.get_by_text("Bilans", exact=True).first.click()
        page.wait_for_timeout(1500)
        shot(page, "36_bilans.png")
        print("--- LABELS BILANS ---")
        dump_labels(page)

        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(600)
        page.get_by_text("Accueil", exact=True).first.click()
        page.wait_for_timeout(1400)
        shot(page, "37_home_with_data.png")

        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(600)
        page.get_by_text("Paramètres", exact=True).first.click()
        page.wait_for_timeout(1400)
        shot(page, "38_settings.png")

        page.get_by_text("Sombre", exact=True).first.click()
        page.wait_for_timeout(1200)
        shot(page, "39_settings_dark.png")
        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(600)
        page.get_by_text("Accueil", exact=True).first.click()
        page.wait_for_timeout(1400)
        shot(page, "40_home_dark.png")

        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(600)
        page.get_by_text("Paramètres", exact=True).first.click()
        page.wait_for_timeout(1000)
        page.get_by_text("Clair", exact=True).first.click()
        page.wait_for_timeout(900)
        page.get_by_text("Codes d'accès", exact=False).first.click()
        page.wait_for_timeout(1200)
        shot(page, "41_access_codes.png")
        page.get_by_role("button", name="Modifier").first.click()
        page.wait_for_timeout(800)
        shot(page, "42_code_dialog.png")
        page.get_by_role("button", name="Annuler").click()
        page.wait_for_timeout(600)
        page.get_by_role("button", name="Retour").click()
        page.wait_for_timeout(900)

        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(600)
        page.get_by_text("Notes", exact=True).first.click()
        page.wait_for_timeout(1200)
        note_input = page.locator('input[aria-label="Écrire une note…"]').first
        note_input.click()
        page.keyboard.type("Rappeler la Sté Bâti Plus pour les planches.")
        page.get_by_role("button", name="Ajouter").click()
        page.wait_for_timeout(1200)
        shot(page, "43_notes.png")
        print("--- LABELS NOTES ---")
        dump_labels(page)

        print("--- ERRORS ---")
        for error in errors:
            print(error)

        browser.close()


if __name__ == "__main__":
    main()
