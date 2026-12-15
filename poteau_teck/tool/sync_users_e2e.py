"""Essai de bout en bout des comptes nominatifs (Paramètres → Codes d'accès).

Prérequis :
- API sur http://127.0.0.1:8000 (base fraîche, codes 1234 / 5678) ;
- build/web servi sur http://127.0.0.1:8080 ;
- Playwright + Chrome, Python.

Exécution : python tool/sync_users_e2e.py
"""

import json
import sys
import urllib.request
import uuid
from pathlib import Path

from playwright.sync_api import Page, sync_playwright

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "screens"
SHOTS.mkdir(exist_ok=True)
BASE = "http://127.0.0.1:8080"
API = "http://127.0.0.1:8000/api/v1"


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


def labels(page: Page):
    return page.evaluate(
        """() => [...document.querySelectorAll('flt-semantics, [role]')]
            .map(n => (n.getAttribute('aria-label') || n.textContent || '').trim())
            .filter(Boolean)"""
    )


def page_text(page: Page) -> str:
    return "\n".join(labels(page))


def api_call(method: str, path: str, body=None, token=None, device_id=None):
    data = None if body is None else json.dumps(body).encode()
    headers = {"Content-Type": "application/json", "Accept": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
        headers["X-Device-Id"] = device_id
    request = urllib.request.Request(API + path, data=data, headers=headers, method=method)
    with urllib.request.urlopen(request, timeout=20) as response:
        raw = response.read().decode()
        return json.loads(raw) if raw else {}


def api_login(code: str):
    device_id = str(uuid.uuid4())
    response = api_call(
        "POST",
        "/auth/login",
        {
            "code": code,
            "device": {
                "id": device_id,
                "name": "E2E Python",
                "platform": "python",
                "app_version": "1.0.0",
            },
        },
    )
    return response["token"], device_id, response


def login_ui(page: Page, code: str):
    page.goto(BASE, wait_until="load", timeout=120000)
    page.wait_for_timeout(7000)
    page.keyboard.type(code)
    page.keyboard.press("Enter")
    page.wait_for_timeout(7000)
    enable_semantics(page)


def click_text(page: Page, text: str, *, exact: bool = False):
    for _ in range(3):
        try:
            page.get_by_text(text, exact=exact).first.click(timeout=4000)
            return
        except Exception:  # noqa: BLE001
            enable_semantics(page)
            page.wait_for_timeout(500)
    raise RuntimeError(f"Texte introuvable : {text}")


def main():
    sys.stdout.reconfigure(encoding="utf-8")

    with sync_playwright() as p:
        browser = p.chromium.launch(
            channel="chrome",
            headless=True,
            args=["--enable-unsafe-swiftshader", "--disable-web-security"],
        )
        errors: list[str] = []

        context = browser.new_context(viewport={"width": 412, "height": 915})
        page = context.new_page()
        page.on("pageerror", lambda exc: errors.append(f"pageerror: {exc}"))

        login_ui(page, "1234")
        print("URL après connexion:", page.url)

        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(900)
        click_text(page, "Paramètres")
        page.wait_for_timeout(1800)
        enable_semantics(page)

        # Fait défiler jusqu'à la carte Codes d'accès puis l'ouvre.
        for _ in range(8):
            if "Codes d'accès" in page_text(page):
                break
            page.mouse.wheel(0, 700)
            page.wait_for_timeout(500)
        page.wait_for_timeout(500)
        print("Paramètres contient Codes d'accès:",
              "Codes d'accès" in page_text(page))
        click_text(page, "Codes d'accès")
        page.wait_for_timeout(2500)
        enable_semantics(page)
        text = page_text(page)
        print("PAGE CODES:", [line for line in text.split("\n") if line][:20])
        page.screenshot(path=str(SHOTS / "70_users_access_codes.png"))

        if "Ajouter" not in text:
            print("ERREUR: bouton Ajouter absent")
            browser.close()
            return 1

        page.get_by_role("button", name="Ajouter").first.click()
        page.wait_for_timeout(1200)
        page.keyboard.type("Awa Dossou")
        page.keyboard.press("Tab")
        page.wait_for_timeout(200)
        page.keyboard.type("246810")
        page.keyboard.press("Tab")
        page.wait_for_timeout(200)
        page.keyboard.type("246810")
        page.wait_for_timeout(300)
        enable_semantics(page)
        page.screenshot(path=str(SHOTS / "71_users_add_dialog.png"))
        click_text(page, "Créer le compte")
        page.wait_for_timeout(5000)
        enable_semantics(page)

        token, device_id, _ = api_login("1234")
        users = api_call("GET", "/users", token=token, device_id=device_id).get("users", [])
        print("UTILISATEURS SERVEUR:", [(u["name"], u["role"], u["is_active"]) for u in users])
        created_ok = "Awa Dossou" in page_text(page)
        print("AWA DANS L'UI:", created_ok)
        page.screenshot(path=str(SHOTS / "72_users_after_create.png"))

        # Connexion d'un second appareil avec le code personnel d'Awa.
        context2 = browser.new_context(viewport={"width": 412, "height": 915})
        page2 = context2.new_page()
        page2.on("pageerror", lambda exc: errors.append(f"pageerror2: {exc}"))
        login_ui(page2, "246810")
        print("URL AWA:", page2.url)
        awa_text = page_text(page2)
        login_ok = "Bonjour, Awa Dossou" in awa_text
        print("BONJOUR AWA:", login_ok)
        page2.screenshot(path=str(SHOTS / "73_employee_login.png"))

        # Reconnexion hors ligne d'Awa avec son code personnel.
        context2.route("**/api/v1/**", lambda route: route.abort())
        page2.reload(wait_until="load", timeout=120000)
        page2.wait_for_timeout(7000)
        page2.keyboard.type("246810")
        page2.keyboard.press("Enter")
        page2.wait_for_timeout(7000)
        enable_semantics(page2)
        offline_text = page_text(page2)
        print("HORS LIGNE AWA:", "Bonjour, Awa Dossou" in offline_text)
        page2.screenshot(path=str(SHOTS / "74_employee_offline_login.png"))

        print("--- ERREURS PAGE ---")
        for error in errors:
            print(error)

        browser.close()

    return 0


if __name__ == "__main__":
    sys.exit(main())
