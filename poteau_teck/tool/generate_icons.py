"""Génère le logo et les icônes Poteau Teck (Web, Android, Windows).

Logo : monogramme géométrique « PT » (P ivoire, T bois de teck doré) avec une
feuille de teck dans le creux du P, sur un fond vert forêt dégradé.

Exécution : python tool/generate_icons.py depuis la racine du projet.
Le dessin est réalisé en 1024 px (calcul en 2048 px puis réduction de haute
qualité).
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SIZE = 1024
S = 2048  # rendu 2x puis réduction

# Palette de marque (alignée sur AppColors.green / greenDeep).
BG_TOP = (37, 133, 86)
BG_BOTTOM = (14, 62, 38)
CREAM = (248, 244, 234, 255)
GOLD_TOP = (244, 204, 128)
GOLD_BOTTOM = (214, 148, 58)
LEAF_TOP = (249, 216, 148)
LEAF_BOTTOM = (225, 166, 78)
VEIN = (20, 79, 50, 255)


def _lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def _gradient(size, top, bottom):
    image = Image.new("RGB", (size, size))
    pixels = image.load()
    for y in range(size):
        ty = y / (size - 1)
        for x in range(size):
            t = min(1.0, (x / (size - 1)) * 0.55 + ty * 0.45)
            pixels[x, y] = _lerp(top, bottom, t)
    return image


def _bezier(p0, p1, p2, p3, steps=100):
    points = []
    for i in range(steps + 1):
        t = i / steps
        mt = 1 - t
        points.append(
            (
                mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0],
                mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1],
            )
        )
    return points


def _r(x0, y0, x1, y1):
    return [x0 * 2, y0 * 2, x1 * 2, y1 * 2]


def _e(cx, cy, radius):
    return [(cx - radius) * 2, (cy - radius) * 2, (cx + radius) * 2, (cy + radius) * 2]


def build_master():
    background = _gradient(S, BG_TOP, BG_BOTTOM).convert("RGBA")

    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((-520, -640, 1350, 1230), fill=(255, 255, 255, 18))
    glow = glow.filter(ImageFilter.GaussianBlur(130))
    background = Image.alpha_composite(background, glow)

    # Silhouette de feuille discrète en bas à droite.
    silhouette = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sd = ImageDraw.Draw(silhouette)
    leaf_bg = (
        _bezier((596, 866), (682, 704), (823, 664), (932, 686))
        + _bezier((932, 686), (904, 820), (772, 914), (596, 866))
    )
    sd.polygon([(x * 2, y * 2) for x, y in leaf_bg], fill=(255, 255, 255, 13))
    background = Image.alpha_composite(background, silhouette)

    emblem = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    top, bottom = 292, 836
    post_x = 280
    half = 44
    cx, cy, outer_r, inner_r = 408, 410, 162, 74

    # Lettre P (ivoire) : fût arrondi + bol en D, moins le creux en D.
    p_mask = Image.new("L", (S, S), 0)
    pd = ImageDraw.Draw(p_mask)
    pd.rounded_rectangle(
        _r(post_x - half, top - half, post_x + half, bottom + half),
        radius=half * 2,
        fill=255,
    )
    pd.rectangle(_r(post_x, top - half, cx, cy + outer_r), fill=255)
    pd.ellipse(_e(cx, cy, outer_r), fill=255)
    pd.rectangle(_r(post_x + half, cy - inner_r, cx, cy + inner_r), fill=0)
    pd.ellipse(_e(cx, cy, inner_r), fill=0)
    emblem.paste(Image.new("RGBA", (S, S), CREAM), (0, 0), p_mask)

    # Lettre T (or teck) : barre et fût arrondis.
    t_x0, t_x1 = 656, 852
    stem_x = (t_x0 + t_x1) / 2
    t_mask = Image.new("L", (S, S), 0)
    td = ImageDraw.Draw(t_mask)
    td.rounded_rectangle(
        _r(t_x0 - half, top - half, t_x1 + half, top + half),
        radius=half * 2,
        fill=255,
    )
    td.rounded_rectangle(
        _r(stem_x - half, top - half, stem_x + half, bottom + half),
        radius=half * 2,
        fill=255,
    )
    gold = _gradient(S, GOLD_TOP, GOLD_BOTTOM).convert("RGBA")
    emblem.paste(gold, (0, 0), t_mask)

    # Feuille de teck dans le creux du P.
    lcx, lcy = 404, 412
    start = (lcx - 46, lcy - 2)
    tip = (lcx + 48, lcy - 28)
    leaf_top = _bezier(start, (lcx - 20, lcy - 50), (lcx + 18, lcy - 48), tip)
    leaf_bottom = _bezier(tip, (lcx + 16, lcy + 10), (lcx - 16, lcy + 40), start)
    leaf_mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(leaf_mask).polygon(
        [(x * 2, y * 2) for x, y in (leaf_top + leaf_bottom)],
        fill=255,
    )
    leaf_gold = _gradient(S, LEAF_TOP, LEAF_BOTTOM).convert("RGBA")
    emblem.paste(leaf_gold, (0, 0), leaf_mask)
    vein = _bezier((lcx - 30, lcy - 2), (lcx - 10, lcy - 15), (lcx + 10, lcy - 22), (lcx + 34, lcy - 26))
    ImageDraw.Draw(emblem).line(
        [(x * 2, y * 2) for x, y in vein],
        fill=VEIN,
        width=5 * 2,
        joint="curve",
    )

    # Centre l'emblème dans le carré.
    bbox = emblem.split()[3].getbbox()
    cropped = emblem.crop(bbox)
    target_height = 600 * 2
    scale = target_height / cropped.height
    new_w = int(round(cropped.width * scale))
    new_h = int(round(cropped.height * scale))
    cropped = cropped.resize((new_w, new_h), Image.LANCZOS)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    layer.alpha_composite(cropped, ((S - new_w) // 2, (S - new_h) // 2))
    background = Image.alpha_composite(background, layer)

    return background.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)


def save_png(master, path, size, rounded=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    image = master.resize((size, size), Image.LANCZOS)
    if rounded:
        image = image.convert("RGBA")
        mask = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            (0, 0, size - 1, size - 1),
            radius=int(round(size * 0.225)),
            fill=255,
        )
        image.putalpha(mask)
    image.save(path, "PNG")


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

    save_png(
        master,
        ROOT / "android" / "app" / "src" / "main" / "res" / "drawable-nodpi" / "launch_logo.png",
        300,
        rounded=True,
    )

    ico = ROOT / "windows" / "runner" / "resources" / "app_icon.ico"
    if ico.parent.exists():
        master.resize((256, 256), Image.LANCZOS).save(
            ico,
            format="ICO",
            sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
        )

    print("Logo et icônes générés :", icon_source)


if __name__ == "__main__":
    main()
