"""Crée une facture dans l'app Web synchronisée et vérifie sa présence côté API.

Prérequis : API sur 127.0.0.1:8000, build/web servi sur 127.0.0.1:8080,
matériel « Chandelle sync E2E » déjà synchronisé (ou créé ici).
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
            "device": {"id": device_id, "name": "E2E Python", "platform": "python"},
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

        page.goto(BASE, wait_until="load", timeout=120000)
        page.wait_for_timeout(6000)
        page.keyboard.type("1234")
        page.keyboard.press("Enter")
        page.wait_for_timeout(8000)
        enable_semantics(page)
        print("URL:", page.url)

        # Nouvelle location.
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

        type_field("Particulier ou entreprise", "Koffi Sync E2E")
        type_field("Ex. Savè, Ouèdèmè", "Savè")

        page.mouse.move(200, 700)
        page.mouse.wheel(0, 700)
        page.wait_for_timeout(800)

        page.get_by_role("button", name="Ajouter une ligne").first.click()
        page.wait_for_timeout(1000)
        page.get_by_text("Chandelle sync E2E", exact=False).last.click()
        page.wait_for_timeout(1000)

        inputs = page.evaluate(
            """() => [...document.querySelectorAll('input')]
                .filter(e => e.getBoundingClientRect().width > 0)
                .map(e => ({label: e.getAttribute('aria-label'), value: e.value,
                            rect: e.getBoundingClientRect().toJSON()}))"""
        )
        print("INPUTS LIGNE:", inputs)

        # Même disposition que le parcours validé : quantité / prix / jours.
        page.mouse.click(92, 622)
        page.keyboard.press("Control+A")
        page.keyboard.type("2")
        page.mouse.click(283, 622)
        page.keyboard.press("Control+A")
        page.keyboard.type("5000")
        page.mouse.click(206, 712)
        page.keyboard.press("Control+A")
        page.keyboard.type("4")
        page.wait_for_timeout(400)

        page.get_by_role("button", name="Ajouter la ligne").click()
        page.wait_for_timeout(1200)
        page.get_by_role("button", name="Enregistrer").click()
        page.wait_for_timeout(7000)

        print("URL APRÈS ENREGISTREMENT:", page.url)
        page.screenshot(path="screens/62_sync_document.png")

        try:
            token, device_id = api_login("1234")
            documents = api_get("/documents", token, device_id)
            print("DOCUMENTS SERVEUR:", [
                {
                    "number": item["number"],
                    "client": item["client_name"],
                    "total": item["total"],
                    "status": item["status"],
                }
                for item in documents.get("data", [])
            ])
            state = api_get("/sync/state", token, device_id)
            print("ÉTAT:", {k: state.get(k) for k in (
                "server_revision", "bootstrap_required", "open_conflicts")})
            stock = api_get("/stock", token, device_id)
            print("STOCK:", [
                {
                    "name": item["name"],
                    "total": item["total"],
                    "rented": item["rented"],
                    "available": item["available"],
                }
                for item in stock.get("levels", [])
            ])
        except Exception as exc:  # noqa: BLE001
            print("ERREUR API:", exc)

        print("--- ERREURS PAGE ---")
        for error in errors:
            print(error)

        browser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
