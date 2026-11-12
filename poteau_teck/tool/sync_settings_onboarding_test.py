"""Vérifie qu'un nouvel appareil reçoit les paramètres du serveur sans les
écraser avec ses valeurs par défaut.
"""

import json
import sys
import urllib.request
import uuid
from datetime import datetime, timezone

from playwright.sync_api import Page, sync_playwright

BASE = "http://127.0.0.1:8080"
API = "http://127.0.0.1:8000/api/v1"
SERVER_NAME = "ETS POTEAU TECK SERVEUR"


def api_call(method, path, token=None, device_id=None, body=None):
    data = None if body is None else json.dumps(body).encode()
    headers = {"Accept": "application/json"}
    if data is not None:
        headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = "Bearer " + token
        headers["X-Device-Id"] = device_id
    request = urllib.request.Request(
        API + path, data=data, headers=headers, method=method
    )
    return json.loads(urllib.request.urlopen(request, timeout=20).read())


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


def main():
    sys.stdout.reconfigure(encoding="utf-8")

    # Prépare le serveur avec un nom distinctif.
    device_id = str(uuid.uuid4())
    login = api_call(
        "POST",
        "/auth/login",
        body={
            "code": "1234",
            "device": {"id": device_id, "name": "E2E Settings", "platform": "python"},
        },
    )
    token = login["token"]

    settings = api_call("GET", "/settings", token, device_id)["settings"]
    payload = dict(settings)
    payload["name"] = SERVER_NAME
    payload["address"] = "Adresse du serveur"
    payload["owner_name"] = "Armel Serveur"
    payload["employee_name"] = "Employé Serveur"

    now = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    push = api_call(
        "POST",
        "/sync/push",
        token,
        device_id,
        {
            "schema_version": 1,
            "device_id": device_id,
            "operations": [{
                "op_id": str(uuid.uuid4()),
                "action": "upsert",
                "entity": "settings",
                "entity_id": "1",
                "client_updated_at": now,
                "payload": payload,
            }],
        },
    )
    print("PUSH SETTINGS:", push["results"][0]["status"])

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
        page.wait_for_timeout(14000)

        enable_semantics(page)
        print("URL:", page.url)
        page.screenshot(path="screens/68_new_device_home.png")

        page.get_by_role("button", name="Menu").click(force=True)
        page.wait_for_timeout(900)
        page.get_by_role("button", name="Paramètres").click(force=True)
        page.wait_for_timeout(1600)
        enable_semantics(page)

        print("NOM SERVEUR DANS L'UI:", page.get_by_text("SERVEUR", exact=False).count())
        page.screenshot(path="screens/69_new_device_settings.png")

        # Le nouvel appareil ne doit pas avoir écrasé les paramètres serveur.
        check_device = str(uuid.uuid4())
        check_login = api_call(
            "POST",
            "/auth/login",
            body={
                "code": "1234",
                "device": {"id": check_device, "name": "Check", "platform": "python"},
            },
        )
        check = api_call("GET", "/settings", check_login["token"], check_device)["settings"]
        print("NOM SERVEUR APRÈS SYNC:", check["name"])

        print("--- ERREURS PAGE ---")
        for error in errors:
            print(error)

        context.close()
        browser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
