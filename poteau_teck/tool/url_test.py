import sys

from playwright.sync_api import sync_playwright

BASE = "http://127.0.0.1:8080"


def enable_semantics(page):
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
    page.wait_for_timeout(600)


def info(page, label):
    print(label)
    print("  page.url =", page.url)
    print("  location.href =", page.evaluate("window.location.href"))
    print("  history.length =", page.evaluate("history.length"))


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    with sync_playwright() as p:
        browser = p.chromium.launch(
            channel="chrome",
            headless=True,
            args=["--enable-unsafe-swiftshader"],
        )
        page = browser.new_page(viewport={"width": 412, "height": 915})
        page.goto(BASE, wait_until="load", timeout=120000)
        page.wait_for_timeout(7000)
        page.keyboard.type("1234")
        page.keyboard.press("Enter")
        page.wait_for_timeout(2500)
        enable_semantics(page)
        info(page, "après login")

        page.get_by_role("button", name="Ajouter mes matériels").click()
        page.wait_for_timeout(1200)
        info(page, "après go matériels")

        page.get_by_role("button", name="Nouvelle location ou devis").click()
        page.wait_for_timeout(800)
        info(page, "après ouverture feuille")

        page.get_by_text("Nouvelle location", exact=False).first.click()
        page.wait_for_timeout(1500)
        info(page, "après push formulaire")

        page.go_back()
        page.wait_for_timeout(1200)
        info(page, "après back navigateur")

        browser.close()


if __name__ == "__main__":
    main()
