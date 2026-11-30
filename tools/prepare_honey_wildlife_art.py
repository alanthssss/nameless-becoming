"""Register the painted source poses around each animal's thorax and trim its shed loot."""
from pathlib import Path

from PIL import Image


SOURCE = Path(__file__).resolve().parents[1] / "docs/art/honey-regional-creatures"
ART = SOURCE.parents[2] / "prototypes/swarm-flight/art"
LANCZOS = Image.Resampling.LANCZOS


def clean(image):
    image = image.convert("RGBA")
    alpha = image.getchannel("A")
    image.putalpha(alpha.point(lambda value: 0 if value < 17 else round((value - 17) * 255 / 238)))
    return image


def field_assets():
    source = Image.open(SOURCE / "guard-poses.png")
    sheet = Image.new("RGBA", (512, 384))
    poses = [
        # Source box, thorax on source, scale into a 256 x 192 frame
        ((190, 0, 705, 436), (453, 232), .40),
        ((980, 105, 1640, 321), (1314, 229), .36),
        ((90, 442, 744, 854), (465, 690), .32),
        ((961, 540, 1632, 875), (1330, 679), .33),
    ]
    for index, (box, pivot, scale) in enumerate(poses):
        pose = clean(source.crop(box))
        pose = pose.resize((round(pose.width * scale), round(pose.height * scale)), LANCZOS)
        x = index % 2 * 256 + 128 - round((pivot[0] - box[0]) * scale)
        y = index // 2 * 192 + 96 - round((pivot[1] - box[1]) * scale)
        sheet.alpha_composite(pose, (x, y))
    sheet.save(ART / "honey-field-guard-poses.webp", lossless=True, method=6)

    loot = Image.open(SOURCE / "loot.png")
    for index, name in enumerate(["wing-scale", "hwamei-feather"]):
        specimen = clean(loot.crop((index * 887, 0, (index + 1) * 887, 887)))
        specimen = specimen.crop(specimen.getbbox())
        specimen.thumbnail((180, 180), LANCZOS)
        icon = Image.new("RGBA", (192, 192))
        icon.alpha_composite(specimen, ((192 - specimen.width) // 2, (192 - specimen.height) // 2))
        icon.save(ART / f"honey-{name}.webp", lossless=True, method=6)


def stock_shelf(image):
    """Apply only the lower-tier goods in native 1586 x 992 painting coordinates."""
    stock = Image.open(SOURCE / "stocked-shelf.png").resize((246, 58), LANCZOS)
    image.paste(stock, (237, 449), stock)


def add_empty_pan(atlas):
    pan = Image.open(SOURCE / "petal-pan.png")
    pan.thumbnail((57, 25), LANCZOS)
    atlas.alpha_composite(pan, ((58 - pan.width) // 2, (30 - pan.height) // 2))


if __name__ == "__main__":
    field_assets()
