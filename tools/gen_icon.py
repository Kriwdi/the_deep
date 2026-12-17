"""Draws DEEP's application icon (self-made, no third-party art): a brass
porthole looking into deep water, light shafts from above, a diver going
down towards a faint glow, bubbles rising.
Run: python3 tools/gen_icon.py -> assets/icon/deep.png (256 px, window icon)
                                  assets/icon/deep.ico (16-256 px, exe/shortcuts)
"""
import math
import os
from PIL import Image, ImageDraw, ImageFilter

S = 1024  # drawn large, scaled down for each size
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "icon")


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def draw():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    c = S / 2
    r_out = S * 0.48
    r_in = S * 0.38
    # The water behind the glass: teal at the top to near black at the bottom.
    water = Image.new("RGBA", (S, S))
    wd = ImageDraw.Draw(water)
    for y in range(S):
        t = y / S
        wd.line([(0, y), (S, y)], fill=lerp((26, 150, 170, 255), (2, 14, 30, 255), min(1.0, t * 1.15)))
    # Light shafts fanning down from the surface.
    rays = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    for i, (x0, w) in enumerate([(0.3, 0.05), (0.45, 0.08), (0.58, 0.045), (0.7, 0.06)]):
        top = S * x0
        rd.polygon([(top - S * w * 0.4, 0), (top + S * w * 0.4, 0), (top + S * w * 1.6 + S * 0.12, S), (top - S * w * 0.2 + S * 0.12, S)],
                   fill=(190, 240, 235, 70))
    rays = rays.filter(ImageFilter.GaussianBlur(S * 0.02))
    water = Image.alpha_composite(water, rays)
    # A faint glow in the deep, where the diver is heading.
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gx, gy = c + S * 0.08, c + S * 0.27
    gd.ellipse([gx - S * 0.12, gy - S * 0.07, gx + S * 0.12, gy + S * 0.07], fill=(80, 255, 220, 120))
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.04))
    water = Image.alpha_composite(water, glow)
    wd = ImageDraw.Draw(water)
    # The diver: head down, a dark silhouette with a yellow tank and fins.
    ang = math.radians(-28)

    def P(x, y):
        # Diver-local (x right, y down along the body) -> image.
        dx, dy = x * S, y * S
        return (c - S * 0.03 + dx * math.cos(ang) - dy * math.sin(ang), c - S * 0.02 + dx * math.sin(ang) + dy * math.cos(ang))

    body = (8, 20, 30, 255)
    wd.polygon([P(-0.055, -0.12), P(0.055, -0.12), P(0.05, 0.1), P(-0.05, 0.1)], fill=body)          # torso
    wd.ellipse([P(-0.05, 0.1)[0] - S * 0.05, P(0, 0.15)[1] - S * 0.05, P(0.05, 0.1)[0] + S * 0.0, P(0, 0.15)[1] + S * 0.05], fill=body)
    hx, hy = P(0.0, 0.17)
    wd.ellipse([hx - S * 0.045, hy - S * 0.045, hx + S * 0.045, hy + S * 0.045], fill=body)          # head
    mx, my = P(0.03, 0.18)
    wd.ellipse([mx - S * 0.02, my - S * 0.016, mx + S * 0.02, my + S * 0.016], fill=(120, 230, 230, 255))  # mask glint
    wd.polygon([P(-0.035, -0.08), P(0.0, -0.1), P(0.0, 0.07), P(-0.035, 0.06)], fill=(240, 180, 30, 255))  # tank
    for side in (-1, 1):
        wd.line([P(side * 0.03, -0.12), P(side * 0.045, -0.26)], fill=body, width=int(S * 0.038))   # legs
        wd.polygon([P(side * 0.045 - 0.03, -0.26), P(side * 0.045 + 0.03, -0.26), P(side * 0.07 + 0.04, -0.37), P(side * 0.07 - 0.04, -0.37)],
                   fill=(10, 26, 36, 255))                                                          # fins
        wd.line([P(side * 0.055, 0.04), P(side * 0.12, 0.2)], fill=body, width=int(S * 0.03))       # arms
    # Torch beam from the diver's hand into the deep.
    beam = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bd = ImageDraw.Draw(beam)
    a = P(0.12, 0.2)
    bd.polygon([a, (gx - S * 0.1, gy + S * 0.02), (gx + S * 0.05, gy + S * 0.09)], fill=(255, 240, 190, 90))
    beam = beam.filter(ImageFilter.GaussianBlur(S * 0.012))
    water = Image.alpha_composite(water, beam)
    wd = ImageDraw.Draw(water)
    # Bubbles rising from the regulator.
    for i, (bx, by, br) in enumerate([(0.02, 0.0, 0.018), (0.0, -0.07, 0.014), (0.03, -0.13, 0.022), (0.01, -0.2, 0.012), (0.04, -0.25, 0.016)]):
        x, y = P(0.06 + bx, 0.2)[0] + bx * S, c - S * 0.12 + by * S * 1.4
        rr = br * S
        wd.ellipse([x - rr, y - rr, x + rr, y + rr], outline=(200, 245, 250, 230), width=max(2, int(S * 0.006)))
    # Cut the water to the glass circle.
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse([c - r_in, c - r_in, c + r_in, c + r_in], fill=255)
    img.paste(water, (0, 0), mask)
    # Glass sheen.
    sheen = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(sheen).arc([c - r_in * 0.86, c - r_in * 0.86, c + r_in * 0.86, c + r_in * 0.86], 200, 250,
                              fill=(255, 255, 255, 90), width=int(S * 0.025))
    sheen = sheen.filter(ImageFilter.GaussianBlur(S * 0.006))
    img = Image.alpha_composite(img, sheen)
    # The brass ring with bolts.
    d = ImageDraw.Draw(img)
    steps = 60
    for k in range(steps):
        t = k / steps
        rr = r_out - (r_out - r_in) * t
        col = lerp((250, 214, 130, 255), (120, 80, 30, 255), abs(t - 0.35) * 1.6)
        d.ellipse([c - rr, c - rr, c + rr, c + rr], outline=col, width=int((r_out - r_in) / steps) + 2)
    d.ellipse([c - r_in, c - r_in, c + r_in, c + r_in], outline=(60, 38, 14, 255), width=int(S * 0.012))
    d.ellipse([c - r_out, c - r_out, c + r_out, c + r_out], outline=(70, 44, 16, 255), width=int(S * 0.01))
    rb = (r_out + r_in) / 2
    for k in range(8):
        a2 = math.tau * k / 8 + math.pi / 8
        bx, by = c + math.cos(a2) * rb, c + math.sin(a2) * rb
        br = S * 0.024
        d.ellipse([bx - br, by - br, bx + br, by + br], fill=(95, 62, 22, 255))
        d.ellipse([bx - br * 0.65, by - br * 0.8, bx + br * 0.45, by + br * 0.3], fill=(240, 205, 120, 255))
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    big = draw()
    big.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, "deep.png"))
    sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    big.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, "deep.ico"), sizes=sizes)


if __name__ == "__main__":
    main()
