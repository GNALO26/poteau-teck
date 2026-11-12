"""Contrôle visuel du refresh design : mobile 412 px + desktop 1440 px."""

import sys
from pathlib import Path

from playwright.sync_api import Page, sync_playwright

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "screens"
BASE = "http://127.0.0.1:8080"


def shot(page: Page, name: str, delay=800):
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


def add_material(page: Page, name: str, qty: int):
    page.get_by_role("button", name="Ajouter un matériel").first.click()
    page.wait_for_timeout(900)
    page.keyboard.type(name)
    page.keyboard.press("Tab")
    page.keyboard.press("Tab")
    page.keyboard.type(str(qty))
    page.get_by_role("button", name="Ajouter", exact=True).click()
    page.wait_for_timeout(1200)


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
        page.wait_for_timeout(2600)
        enable_semantics(page)
        shot(page, "100_home_empty_phone.png")

        page.set_viewport_size({"width": 1440, "height": 1000})
        page.wait_for_timeout(1400)
        shot(page, "101_home_empty_desktop.png")

        page.get_by_role("button", name="Navigation", exact=True).click()
        page.wait_for_timeout(700)
        page.get_by_role("button", name="Matériels", exact=True).click()
        page.wait_for_timeout(1400)
        shot(page, "102_materials_empty_desktop.png")

        add_material(page, "Chandelle 3,20 m", 300)
        add_material(page, "Planche de 30 cm", 400)
        add_material(page, "Tirant", 250)
        add_material(page, "Brouette", 20)
        shot(page, "103_materials_grid_desktop.png")

        page.get_by_role("button", name="Navigation", exact=True).click()
        page.wait_for_timeout(700)
        page.get_by_role("button", name="Accueil", exact=True).click()
        page.wait_for_timeout(1800)
        shot(page, "104_home_data_desktop.png")

        page.set_viewport_size({"width": 412, "height": 915})
        page.wait_for_timeout(1500)
        shot(page, "105_home_data_phone.png")

        page.get_by_role("button", name="Menu", exact=True).click()
        page.wait_for_timeout(900)
        page.get_by_role("button", name="Matériels", exact=True).click()
        page.wait_for_timeout(1400)
        shot(page, "106_materials_phone.png")

        print("--- ERRORS ---")
        for error in errors:
            print(error)

        browser.close()


if __name__ == "__main__":
    main()
