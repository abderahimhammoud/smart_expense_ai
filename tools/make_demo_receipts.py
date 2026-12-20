"""Render only invented shops and transactions. Run with Python and Pillow."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[1] / "assets" / "demo_receipts"
OUT.mkdir(parents=True, exist_ok=True)
rng = Random(31)


def font(size, bold=False):
    for name in (("arialbd.ttf", "DejaVuSans-Bold.ttf") if bold else
                 ("arial.ttf", "DejaVuSans.ttf")):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default(size)


def render(name, shop, products, totals, noisy=False):
    paper = Image.new("RGB", (820, 1080), "#fffdf6")
    pen = ImageDraw.Draw(paper)
    pen.text((410, 95), shop, "#122135", font(52, True), anchor="mm")
    pen.text((410, 173), "DÉMO   /   12.12.2026", "#364450", font(30), anchor="mm")
    y = 240
    for section in (products, totals):
        pen.line((55, y, 765, y), "#566570", 2)
        y += 60
        for label, price in section:
            strong = label in ("TOTAL TTC", "NET A PAYER")
            style = font(43 if strong else 36, strong)
            pen.text((55, y), label, "#151b23", style, anchor="lm")
            pen.text((765, y), price, "#151b23", style, anchor="rm")
            y += 79
    pen.text((410, 990), "Merci de votre visite", "#334045", font(32), anchor="mm")
    if noisy:
        for _ in range(19000):
            pen.point((rng.randrange(820), rng.randrange(1080)), (186, 181, 170))
        paper = paper.rotate(4, Image.Resampling.BICUBIC, expand=True, fillcolor="#574538")
    paper.save(OUT / (name + ".png"))


basket = [("Pain", "4,50"), ("Riz", "20,00"), ("Pommes", "15,00")]
render("marche", "MARCHÉ LUNÉA", basket,
       [("TOTAL TTC", "39,50 MAD"), ("ESPECES", "40,00"), ("RENDU", "0,50")])
render("restaurant", "BISTRO ORBITE", [("Menu duo", "100,00")],
       [("HT", "100,00"), ("TVA", "20,00"), ("TOTAL TTC", "120,00 DH")])
render("incline", "ÉPICERIE NÉBULA", basket, [("NET A PAYER", "39,50 DH")], True)

tag = Image.new("RGB", (1100, 670), "#1b3441")
draw = ImageDraw.Draw(tag)
draw.rounded_rectangle((65, 78, 1035, 592), 32, "#ffdb66")
draw.text((550, 228), "Casque audio", "#202732", font(80), anchor="mm")
draw.text((550, 407), "299,00 DH", "#152437", font(128, True), anchor="mm")
tag.save(OUT / "casque.png")
