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


MONO = "/System/Library/Fonts/Menlo.ttc"

# Rows of topic chips above and below the headline: (y, text size, [(topic, value), ...]), each row centered.
# The two rows nearest the headline fit the tightest crop (search results, about 2180x1450 around the safe area);
# the rows beyond them show in the wider header crop and in full-canvas placements.
CHIP_ROWS = [
    (30, 46, [("boat/bilge/level", "3 cm"), ("factory/line1/conveyor/speed", "1.2 m/s"), ("sensors/+/status", "online")]),
    (245, 46, [("garden/soil/moisture", "48%"), ("office/co2", "612 ppm"), ("home/garage/door", "closed")]),
    (455, 50, [("home/livingroom/temperature", "21.5"), ("home/kitchen/light", "on")]),
    (1700, 50, [("factory/line1/press", "210 bar"), ("greenhouse/humidity", "71%")]),
    (1915, 46, [("home/hall/motion", "clear"), ("workshop/3d-printer/progress", "64%"), ("pool/ph", "7.3")]),
    (2130, 46, [("solar/inverter/power", "3.4 kW"), ("home/bedroom/blinds", "open"), ("garage/ev/charge", "80%")]),
]


def chip(text_size, topic, value):
    topic_font = ImageFont.truetype(MONO, text_size)
    value_font = ImageFont.truetype(MONO, text_size, index=1)
    probe = ImageDraw.Draw(Image.new("RGB", (1, 1)))
    pad, gap, dot = round(text_size * 0.75), round(text_size * 0.7), round(text_size * 0.42)
    topic_w, value_w = probe.textlength(topic, font=topic_font), probe.textlength(value, font=value_font)
    size = (round(pad + dot + gap * 0.6 + topic_w + gap + value_w + pad), round(text_size * 2.3))
    pill = Image.new("RGBA", size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(pill)
    draw.rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), size[1] // 2, fill=(255, 255, 255, 236))
    mid = size[1] / 2
    draw.ellipse((pad, mid - dot / 2, pad + dot, mid + dot / 2), fill=(52, 199, 89))
    x = pad + dot + gap * 0.6
    draw.text((x, mid), topic, font=topic_font, fill=(60, 48, 44), anchor="lm")
    draw.text((x + topic_w + gap, mid), value, font=value_font, fill=(214, 72, 0), anchor="lm")
    return pill


def compose_universal():
    """The 5244x2950 universal creative asset (product page header and search results) for the app on every device.

    Apple crops it per device, so the headline stays inside the art safe area
    (1402x962 at x 1921, y 660). The topic chips around it are auxiliary art.
    """
    size = (5244, 2950)
    canvas = gradient(size, ORANGE).convert("RGBA")
    cx, cy = 1921 + 1402 // 2, 660 + 962 // 2

    glow = Image.new("RGBA", size, (255, 226, 120, 0))  # same color at zero alpha, so the blur does not darken the edge
    ImageDraw.Draw(glow).ellipse((cx - 1000, cy - 700, cx + 1000, cy + 700), fill=(255, 226, 120, 150))
    canvas = Image.alpha_composite(canvas, glow.filter(ImageFilter.GaussianBlur(330)))

    for y, text_size, entries in CHIP_ROWS:
        pills = [chip(text_size, topic, value) for topic, value in entries]
        gap = round(text_size * 1.5)
        x = cx - (sum(pill.width for pill in pills) + gap * (len(pills) - 1)) // 2
        for pill in pills:
            shadow = Image.new("RGBA", size, (0, 0, 0, 0))
            ImageDraw.Draw(shadow).rounded_rectangle((x + 10, y + 26, x + pill.width + 10, y + pill.height + 26), pill.height // 2, fill=(110, 30, 0, 110))
            canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(30)))
            canvas.alpha_composite(pill, (x, y))
            x += pill.width + gap

    draw = ImageDraw.Draw(canvas)
    draw.text((cx, cy - 235), "Talk to", font=ImageFont.truetype(FONT, 250, index=BOLD), fill=INK, anchor="mm")
    draw.text((cx, cy + 25), "Your Devices", font=ImageFont.truetype(FONT, 215, index=BOLD), fill=INK, anchor="mm")
    draw.text((cx, cy + 265), "Your MQTT Companion", font=ImageFont.truetype(FONT, 116, index=LIGHT), fill=INK, anchor="mm")

    out = ROOT.parent / "header" / "universal.png"
    canvas.convert("RGB").save(out)
    return out


if __name__ == "__main__":
    print(compose_universal())
    for item in ART:
        print(compose(*item))
