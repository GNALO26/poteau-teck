"""Essai de bout en bout de la synchronisation Web -> API Laravel.

Prérequis :
- API sur http://127.0.0.1:8000 (base fraîche, codes 1234 / 5678) ;
- build/web servi sur http://127.0.0.1:8080 ;
- Playwright + Chrome, Python.

Exécution : python tool/sync_e2e.py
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


def shot(page: Page, name: str, delay: int = 600):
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


def dump_labels(page: Page, limit=120):
    items = page.evaluate(
        """() => {
            const nodes = [...document.querySelectorAll('flt-semantics, [role]')];
            return nodes.map(n => ({
                role: n.getAttribute('role'),
                label: n.getAttribute('aria-label'),
                text: (n.textContent || '').trim().slice(0, 120)
            })).filter(x => x.label || x.text);
        }"""
    )
    for item in items[:limit]:
        print(item)
    return items


def api_login(code: str):
    device_id = str(uuid.uuid4())
    body = json.dumps(
        {
            "code": code,
            "device": {
                "id": device_id,
                "name": "E2E Python",
                "platform": "python",
                "app_version": "1.0.0",
            },
        }
    ).encode()
    request = urllib.request.Request(
        API + "/auth/login",
        data=body,
        headers={"Content-Type": "application/json", "Accept": "application/json"},
    )
    response = json.loads(urllib.request.urlopen(request, timeout=20).read())
    return response["token"], device_id, response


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


def add_material(page: Page, name: str, qty: int):
    page.get_by_role("button", name="Ajouter un matériel").first.click()
    page.wait_for_timeout(900)
    page.keyboard.type(name)
    page.keyboard.press("Tab")
    page.keyboard.press("Tab")
    page.keyboard.type(str(qty))
    page.get_by_role("button", name="Ajouter", exact=True).click()
    page.wait_for_timeout(1500)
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
        page.on(
            "requestfailed",
            lambda req: errors.append(f"requestfailed: {req.url} {req.failure}"),
        )

        page.goto(BASE, wait_until="load", timeout=120000)
        page.wait_for_timeout(7000)
        page.keyboard.type("1234")
        page.keyboard.press("Enter")
        page.wait_for_timeout(6000)

        enable_semantics(page)
        print("URL après connexion:", page.url)
        shot(page, "60_sync_after_login.png")

        labels = dump_labels(page)
        print("--- RECHERCHE SYNCHRONISATION ---")
        for item in labels:
            text = (item.get("label") or "") + " " + (item.get("text") or "")
            if any(
                word in text
                for word in ("Synchro", "synchro", "attente", "Connexion", "Local", "serveur")
            ):
                print(item)

        # Ouvre les matériels par le menu.
        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(900)
        page.get_by_role("button", name="Matériels").click()
        page.wait_for_timeout(1400)
        enable_semantics(page)

        add_material(page, "Chandelle sync E2E", 42)
        page.wait_for_timeout(7000)

        # Vérifie côté serveur.
        try:
            token, device_id, login = api_login("1234")
            materials = api_get("/materials", token, device_id)
            names = [item["name"] for item in materials.get("data", [])]
            print("MATÉRIELS SERVEUR:", names)
            state = api_get("/sync/state", token, device_id)
            print("ÉTAT SERVEUR:", {k: state.get(k) for k in (
                "server_revision", "bootstrap_required", "open_conflicts")})
        except Exception as exc:  # noqa: BLE001
            print("ERREUR API:", exc)

        # Ouvre les paramètres pour voir la carte de synchronisation.
        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(900)
        try:
            page.get_by_role("button", name="Paramètres").click()
        except Exception:  # noqa: BLE001
            page.get_by_text("Paramètres", exact=False).first.click()
        page.wait_for_timeout(1600)
        enable_semantics(page)
        shot(page, "61_sync_settings.png")

        print("--- ERREURS PAGE ---")
        for error in errors:
            print(error)

        browser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
