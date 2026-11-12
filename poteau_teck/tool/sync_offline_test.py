"""Vérifie la file hors ligne : document créé sans API, puis poussé au retour.

Le navigateur bloque les appels `/api/v1/**` via Playwright, sans arrêter le
serveur. Après création locale, le blocage est retiré et la synchronisation
manuelle est déclenchée depuis Paramètres.
"""

import json
import sys
import urllib.request
import uuid

from playwright.sync_api import Page, sync_playwright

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


def api_login(code: str):
    device_id = str(uuid.uuid4())
    body = json.dumps(
        {
            "code": code,
            "device": {"id": device_id, "name": "E2E Offline", "platform": "python"},
        }
    ).encode()
    request = urllib.request.Request(
        API + "/auth/login",
        data=body,
        headers={"Content-Type": "application/json", "Accept": "application/json"},
    )
    response = json.loads(urllib.request.urlopen(request, timeout=20).read())
    return response["token"], device_id


def api_get(path: str, token: str, device_id: str):
    request = urllib.request.Request(
        API + path,
        headers={
            "Authorization": "Bearer " + token,
            "X-Device-Id": device_id,
            "Accept": "application/json",
        },
    )
    return json.loads(urllib.request.urlopen(request, timeout=20).read())


def main():
    sys.stdout.reconfigure(encoding="utf-8")

    with sync_playwright() as p:
        browser = p.chromium.launch(
            channel="chrome",
            headless=True,
            args=["--enable-unsafe-swiftshader", "--disable-web-security"],
        )
        context = browser.new_context(
            viewport={"width": 412, "height": 915},
            device_scale_factor=1,
        )
        page = context.new_page()
        errors = []
        page.on(
            "console",
            lambda msg: errors.append(f"console {msg.type}: {msg.text}")
            if msg.type == "error"
            else None,
        )
        page.on("pageerror", lambda exc: errors.append(f"pageerror: {exc}"))

        page.goto(BASE, wait_until="load", timeout=120000)
        page.wait_for_timeout(6000)
        page.keyboard.type("1234")
        page.keyboard.press("Enter")
        page.wait_for_timeout(12000)
        enable_semantics(page)
        print("URL après connexion:", page.url)

        # Simule la coupure réseau.
        page.route("**/api/v1/**", lambda route: route.abort())
        print("API bloquée")

        page.get_by_role("button", name="Nouvelle location ou devis").click()
        page.wait_for_timeout(900)
        page.get_by_text("Nouvelle location", exact=False).first.click()
        page.wait_for_timeout(1400)
        enable_semantics(page)

        def type_field(label: str, text: str):
            field = page.locator(f'input[aria-label="{label}"]').first
            field.click()
            page.wait_for_timeout(200)
            page.keyboard.type(text)
            page.wait_for_timeout(200)

        type_field("Particulier ou entreprise", "Koffi Offline")
        type_field("Ex. Savè, Ouèdèmè", "Savè")

        page.mouse.move(200, 700)
        page.mouse.wheel(0, 700)
        page.wait_for_timeout(800)

        page.get_by_role("button", name="Ajouter une ligne").first.click()
        page.wait_for_timeout(1000)
        page.get_by_text("Chandelle sync E2E", exact=False).last.click()
        page.wait_for_timeout(1000)

        page.mouse.click(92, 622)
        page.keyboard.press("Control+A")
        page.keyboard.type("1")
        page.mouse.click(283, 622)
        page.keyboard.press("Control+A")
        page.keyboard.type("3000")
        page.mouse.click(206, 712)
        page.keyboard.press("Control+A")
        page.keyboard.type("2")
        page.wait_for_timeout(400)

        page.get_by_role("button", name="Ajouter la ligne").click()
        page.wait_for_timeout(1000)
        page.get_by_role("button", name="Enregistrer").click()
        page.wait_for_timeout(5000)

        print("URL document hors ligne:", page.url)
        page.screenshot(path="screens/66_offline_document.png")

        # Retire le blocage et synchronise manuellement.
        page.unroute("**/api/v1/**")
        print("API rétablie")

        enable_semantics(page)
        try:
            page.get_by_role("button", name="Retour").first.click(force=True)
            page.wait_for_timeout(1200)
        except Exception as exc:  # noqa: BLE001
            print("retour introuvable:", exc)

        page.screenshot(path="screens/66b_after_retour.png")
        enable_semantics(page)
        page.get_by_role("button", name="Menu").click(force=True)
        page.wait_for_timeout(900)
        page.get_by_role("button", name="Paramètres").click(force=True)
        page.wait_for_timeout(1500)
        enable_semantics(page)

        page.mouse.move(200, 700)
        for _ in range(7):
            page.mouse.wheel(0, 1200)
            page.wait_for_timeout(300)

        enable_semantics(page)
        page.wait_for_timeout(500)
        page.screenshot(path="screens/66c_settings_before_sync.png")

        try:
            page.get_by_role("button", name="Synchroniser maintenant").click(
                force=True
            )
            page.wait_for_timeout(10000)
        except Exception as exc:  # noqa: BLE001
            print("bouton sync introuvable:", exc)
            page.evaluate(
                """() => [...document.querySelectorAll('flt-semantics, [role]')]
                    .map(n => (n.getAttribute('aria-label') || n.textContent || '').trim())
                    .filter(Boolean).slice(-80)"""
            )

        page.screenshot(path="screens/67_offline_synced_settings.png")

        try:
            token, device_id = api_login("1234")
            documents = api_get("/documents", token, device_id)
            matches = [
                item for item in documents.get("data", [])
                if item.get("client_name") == "Koffi Offline"
            ]
            print("DOCUMENTS HORS LIGNE SERVEUR:", matches)
            print("TOUS LES DOCUMENTS:", [
                {"number": item["number"], "client": item["client_name"]}
                for item in documents.get("data", [])
            ])
        except Exception as exc:  # noqa: BLE001
            print("ERREUR API:", exc)

        print("--- ERREURS PAGE ---")
        for error in errors:
            print(error)

        context.close()
        browser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
