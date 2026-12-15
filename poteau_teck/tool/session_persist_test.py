"""Vérifie la session persistante : fermer/rouvrir l'application ne redemande
pas le code, et « Se déconnecter » l'efface.

Prérequis : build/web en mode local (sans SYNC_BASE_URL) servi sur
http://127.0.0.1:8080. Exécution : python tool/session_persist_test.py
"""

import sys
from pathlib import Path

from playwright.sync_api import Page, sync_playwright

BASE = "http://127.0.0.1:8080"
SHOTS = Path(__file__).resolve().parent.parent / "screens"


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
        page.wait_for_timeout(600)
    except Exception:
        pass


def has_text(page: Page, needle: str) -> bool:
    return page.evaluate(
        """(needle) => document.body.innerText.includes(needle) ||
            [...document.querySelectorAll('flt-semantics')]
              .some(n => (n.getAttribute('aria-label') || n.textContent || '').includes(needle))""",
        needle,
    )


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    errors = []
    with sync_playwright() as p:
        browser = p.chromium.launch(
            channel="chrome",
            headless=True,
            args=["--enable-unsafe-swiftshader", "--disable-web-security"],
        )
        context = browser.new_context(viewport={"width": 412, "height": 915})
        page = context.new_page()
        page.on("pageerror", lambda exc: errors.append(f"pageerror: {exc}"))

        page.goto(BASE, wait_until="load", timeout=120000)
        page.wait_for_timeout(7000)
        print("URL initiale:", page.url)
        page.keyboard.type("1234")
        page.keyboard.press("Enter")
        page.wait_for_timeout(6000)
        enable_semantics(page)
        print("URL après connexion:", page.url)
        print("ACCUEIL après connexion:", "/home" in page.url)
        page.screenshot(path=str(SHOTS / "80_session_home.png"))

        # Simule une fermeture puis réouverture de l'application.
        page.reload(wait_until="load", timeout=120000)
        page.wait_for_timeout(7000)
        enable_semantics(page)
        print("URL après réouverture:", page.url)
        home_restored = "/home" in page.url
        print("SESSION RESTAURÉE sans code:", home_restored)
        print("BONJOUR visible:", has_text(page, "Bonjour"))
        page.screenshot(path=str(SHOTS / "81_session_restored.png"))

        # Déconnexion explicite : la session doit être effacée.
        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(900)
        enable_semantics(page)
        page.get_by_role("button", name="Se déconnecter").click()
        page.wait_for_timeout(800)
        enable_semantics(page)
        # Confirme dans la boîte de dialogue.
        buttons = page.get_by_role("button", name="Se déconnecter")
        buttons.last.click()
        page.wait_for_timeout(5000)
        print("URL après déconnexion:", page.url)
        logged_out = "/login" in page.url or page.url.rstrip("/") == BASE
        page.screenshot(path=str(SHOTS / "82_session_logged_out.png"))

        page.reload(wait_until="load", timeout=120000)
        page.wait_for_timeout(6000)
        print("URL après réouverture post-déconnexion:", page.url)
        still_logged_out = "/login" in page.url or page.url.rstrip("/") == BASE

        print("--- ERREURS PAGE ---")
        for error in errors:
            print(error)
        browser.close()

    ok = home_restored and logged_out and still_logged_out
    print("RÉSULTAT:", "OK" if ok else "ÉCHEC")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
