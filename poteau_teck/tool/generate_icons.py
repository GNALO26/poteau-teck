"""Génère les icônes Poteau Teck (Web, Android, Windows).

Exécution : python tool/generate_icons.py depuis la racine du projet.
Le dessin est réalisé en 1024 px puis réduit avec un rééchantillonnage
de haute qualité.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SIZE = 1024
GREEN_TOP = (42, 145, 96)
GREEN_BOTTOM = (18, 84, 53)
WHITE = (255, 255, 255, 255)


def draw_monogram(canvas):
    draw = ImageDraw.Draw(canvas)
    font_path = ROOT / "assets" / "fonts" / "Manrope-ExtraBold.ttf"
    font = ImageFont.truetype(str(font_path), 430)
    draw.text(
        (512, 475),
        "PT",
        font=font,
        fill=WHITE,
        anchor="mm",
    )
    # Petit trait de sol, discret, sous le monogramme.
    draw.rounded_rectangle(
        (392, 748, 632, 766),
        radius=9,
        fill=WHITE,
    )


def build_master():
    image = Image.new("RGB", (SIZE, SIZE))
    draw = ImageDraw.Draw(image)
    for y in range(SIZE):
        t = y / (SIZE - 1)
        color = tuple(
            int(GREEN_TOP[i] + (GREEN_BOTTOM[i] - GREEN_TOP[i]) * t)
            for i in range(3)
        )
        draw.line([(0, y), (SIZE, y)], fill=color)

    # Halo discret en haut à gauche
    overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    halo = ImageDraw.Draw(overlay)
    halo.ellipse((-260, -320, 760, 660), fill=(255, 255, 255, 20))
    image = Image.alpha_composite(image.convert("RGBA"), overlay)

    draw_monogram(image)
    return image


def save_png(master, path, size):
    path.parent.mkdir(parents=True, exist_ok=True)
    master.resize((size, size), Image.LANCZOS).save(path, "PNG")


def save_splash(master):
    size = 300
    icon = master.resize((size, size), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size - 1, size - 1), radius=74, fill=255
    )
    icon.putalpha(mask)
    path = (
        ROOT
        / "android"
        / "app"
        / "src"
        / "main"
        / "res"
        / "drawable-nodpi"
        / "launch_logo.png"
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    icon.save(path, "PNG")


def main():
    master = build_master()

    icon_source = ROOT / "assets" / "icon" / "app_icon.png"
    icon_source.parent.mkdir(parents=True, exist_ok=True)
    master.save(icon_source, "PNG")

    for size in (192, 512):
        save_png(master, ROOT / "web" / "icons" / f"Icon-{size}.png", size)
        save_png(
            master,
            ROOT / "web" / "icons" / f"Icon-maskable-{size}.png",
            size,
        )
    save_png(master, ROOT / "web" / "favicon.png", 64)

    android_sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, size in android_sizes.items():
        save_png(
            master,
            ROOT / "android" / "app" / "src" / "main" / "res" / folder / "ic_launcher.png",
            size,
        )

    save_splash(master)

    ico = ROOT / "windows" / "runner" / "resources" / "app_icon.ico"
    master.resize((256, 256), Image.LANCZOS).save(
        ico,
        format="ICO",
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
    )

    print("Icônes générées :", icon_source)


if __name__ == "__main__":
    main()
