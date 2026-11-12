"""Vérifie qu'un deuxième appareil (employé) récupère les données du serveur."""

import sys

from playwright.sync_api import Page, sync_playwright

BASE = "http://127.0.0.1:8080"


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


def dump_labels(page: Page, limit=100):
    items = page.evaluate(
        """() => {
            const nodes = [...document.querySelectorAll('flt-semantics, [role]')];
            return nodes.map(n => ({
                role: n.getAttribute('role'),
                label: n.getAttribute('aria-label'),
                text: (n.textContent || '').trim().slice(0, 130)
            })).filter(x => x.label || x.text);
        }"""
    )
    for item in items[:limit]:
        print(item)
    return items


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
        page.keyboard.type("5678")
        page.keyboard.press("Enter")
        page.wait_for_timeout(12000)

        enable_semantics(page)
        print("URL:", page.url)
        page.screenshot(path="screens/63_employee_sync_home.png")

        print("HAS CLIENT:", page.get_by_text("Koffi Sync E2E", exact=False).count())

        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(900)
        page.get_by_role("button", name="Matériels").click()
        page.wait_for_timeout(1600)
        enable_semantics(page)
        print("HAS MATERIAL:", page.get_by_text("Chandelle sync E2E", exact=False).count())
        page.screenshot(path="screens/64_employee_materials.png")

        page.get_by_role("button", name="Menu").click()
        page.wait_for_timeout(900)
        page.get_by_role("button", name="Locations").click()
        page.wait_for_timeout(1600)
        enable_semantics(page)
        print("HAS DOC NUMBER:", page.get_by_text("FAC-0201", exact=False).count())
        page.screenshot(path="screens/65_employee_locations.png")

        print("--- LABELS ---")
        dump_labels(page)

        print("--- ERREURS PAGE ---")
        for error in errors:
            print(error)

        context.close()
        browser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
