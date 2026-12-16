"""Composes App Store art: the iPhone Duo screenshots and the universal header asset.

Run with a Python that has Pillow: python3 assets/app-store/compose-art.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).parent / "iphone-duo"
FONT = "/System/Library/Fonts/HelveticaNeue.ttc"
BOLD, LIGHT = 1, 7  # face indexes inside the collection
INK = (28, 22, 20)

# Corner colors: top-left, top-right, bottom-left, bottom-right.
ORANGE = ((255, 178, 0), (255, 134, 0), (255, 65, 0), (254, 58, 0))
RED = ((255, 55, 83), (255, 37, 72), (255, 0, 49), (255, 1, 46))
BLUE = ((0, 246, 194), (0, 194, 230), (0, 154, 254), (0, 141, 255))

ART = [
    ("01-unfolded-session", (2853, 2007), ORANGE, "Made for iPhone Duo", "Unfold for the Full Picture", "unfolded/02-session-dark.png"),
    ("02-unfolded-inspect", (2853, 2007), RED, "See Topics Live", "Subscribe, Filter, Inspect", "unfolded/05-message-detail-dark.png"),
    ("03-unfolded-publish", (2853, 2007), BLUE, "Publish in Seconds", "JSON, QoS and Retain at Hand", "unfolded/04-publish-dark.png"),
    ("04-folded-connections", (1398, 2034), ORANGE, "Your MQTT Companion", "Talk to Your Devices", "folded/01-connections-dark.png"),
    ("05-folded-payload", (1398, 2034), RED, "Every Message, Readable", "Formatted JSON at a Glance", "folded/04-message-detail-dark.png"),
    ("06-folded-messages", (1398, 2034), BLUE, "Fold It. Keep Your Place.", "Same Session on Either Screen", "folded/03-messages-dark.png"),
]


def gradient(size, corners):
    tile = Image.new("RGB", (2, 2))
    tile.putdata(list(corners))
    return tile.resize(size, Image.Resampling.BILINEAR, box=(0.5, 0.5, 1.5, 1.5))


def rounded(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius, fill=255)
    return mask


def fit_text(draw, text, face, size, max_width):
    while True:
        font = ImageFont.truetype(FONT, size, index=face)
        if draw.textlength(text, font=font) <= max_width:
            return font
        size -= 4


def compose(name, size, corners, title, subtitle, shot):
    w, h = size
    unit = min(w, h) / 1398  # layout scale relative to the folded width
    canvas = gradient(size, corners)
    draw = ImageDraw.Draw(canvas)

    title_font = fit_text(draw, title, BOLD, round(104 * unit), w * 0.88)
    sub_font = fit_text(draw, subtitle, LIGHT, round(92 * unit), w * 0.88)
    top = round(70 * unit)
    draw.text((w / 2, top), title, font=title_font, fill=INK, anchor="mt")
    sub_top = top + round(132 * unit)
    draw.text((w / 2, sub_top), subtitle, font=sub_font, fill=INK, anchor="mt")
    device_top = sub_top + round(136 * unit)

    screen = Image.open(ROOT / shot).convert("RGB")
    bezel = round(26 * unit)
    side = round(96 * unit)
    scale = min((w - 2 * side - 2 * bezel) / screen.width, (h - device_top - round(70 * unit) - 2 * bezel) / screen.height)
    screen = screen.resize((round(screen.width * scale), round(screen.height * scale)), Image.Resampling.LANCZOS)
    screen_radius = round(118 * unit * scale)
    body_size = (screen.width + 2 * bezel, screen.height + 2 * bezel)
    body_radius = screen_radius + bezel
    x = (w - body_size[0]) // 2

    shadow = Image.new("RGBA", size, (0, 0, 0, 0))
    offset = round(36 * unit)
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x + offset, device_top + offset, x + body_size[0] + offset, device_top + body_size[1] + offset),
        body_radius, fill=(60, 10, 0, 150),
    )
    canvas.paste(Image.alpha_composite(canvas.convert("RGBA"), shadow.filter(ImageFilter.GaussianBlur(40 * unit))).convert("RGB"))

    body = Image.new("RGB", body_size, (8, 8, 9))
    rim = ImageDraw.Draw(body)
    rim.rounded_rectangle((0, 0, body_size[0] - 1, body_size[1] - 1), body_radius, outline=(92, 92, 96), width=max(3, round(5 * unit)))
    body.paste(screen, (bezel, bezel), rounded(screen.size, screen_radius))
    canvas.paste(body, (x, device_top), rounded(body_size, body_radius))

    out = ROOT / "art" / f"{name}.png"
    canvas.save(out)
    return out


LOGO_SVG = Path(__file__).parents[2] / "mqtee/Assets.xcassets/MQTeeLogo.imageset/LogoMQTee_NoBackgroud.svg"


def compose_universal():
    """The 5244x2950 universal creative asset (product page header and search results) for the app on every device.

    Apple crops it per device, so the logo stays inside the art safe area
    (1402x962 at x 1921, y 660). The rings around it are auxiliary art: messages
    spreading out from a broker, with a few subscribers on them.
    """
    import math, subprocess, tempfile

    size = (5244, 2950)
    canvas = gradient(size, ORANGE).convert("RGBA")
    cx, cy = 1921 + 1402 // 2, 660 + 962 // 2

    glow = Image.new("RGBA", size, (255, 226, 120, 0))  # same color at zero alpha, so the blur does not darken the edge
    ImageDraw.Draw(glow).ellipse((cx - 900, cy - 900, cx + 900, cy + 900), fill=(255, 226, 120, 170))
    canvas = Image.alpha_composite(canvas, glow.filter(ImageFilter.GaussianBlur(330)))

    rings = Image.new("RGBA", size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(rings)
    nodes = {1: (205,), 2: (332, 148), 3: (24, 196), 4: (168, 350, 300), 5: (212, 12)}
    for index in range(1, 7):
        radius = 500 + index * 330
        alpha = max(26, 120 - index * 17)
        draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), outline=(255, 255, 255, alpha), width=7)
        for angle in nodes.get(index, ()):
            x = cx + radius * math.cos(math.radians(angle))
            y = cy + radius * math.sin(math.radians(angle))
            dot = 34 - index * 2
            draw.ellipse((x - dot * 2.2, y - dot * 2.2, x + dot * 2.2, y + dot * 2.2), fill=(255, 255, 255, 46))
            draw.ellipse((x - dot, y - dot, x + dot, y + dot), fill=(255, 255, 255, 235))
    canvas = Image.alpha_composite(canvas, rings)

    with tempfile.NamedTemporaryFile(suffix=".png") as raster:
        subprocess.run(["magick", "-background", "none", "-density", "700", str(LOGO_SVG), raster.name], check=True)
        logo = Image.open(raster.name).convert("RGBA")
    height = 700
    logo = logo.resize((round(logo.width * height / logo.height), height), Image.Resampling.LANCZOS)
    at = (cx - logo.width // 2, cy - logo.height // 2)
    shade = Image.new("RGBA", size, (0, 0, 0, 0))
    shade.paste((120, 30, 0, 130), (at[0] + 14, at[1] + 24), logo.getchannel("A"))
    canvas = Image.alpha_composite(canvas, shade.filter(ImageFilter.GaussianBlur(28)))
    canvas.alpha_composite(logo, at)

    out = ROOT.parent / "header" / "universal.png"
    canvas.convert("RGB").save(out)
    return out


if __name__ == "__main__":
    print(compose_universal())
    for item in ART:
        print(compose(*item))
