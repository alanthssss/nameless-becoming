"""Register the painted source poses around each animal's thorax and register its field rewards."""
from pathlib import Path

from PIL import Image, ImageFilter


SOURCE = Path(__file__).resolve().parents[1] / "docs/art/honey-regional-creatures"
ART = SOURCE.parents[2] / "prototypes/swarm-flight/art"
LANCZOS = Image.Resampling.LANCZOS


def clean(image):
    image = image.convert("RGBA")
    alpha = image.getchannel("A")
    image.putalpha(alpha.point(lambda value: 0 if value < 17 else round((value - 17) * 255 / 238)))
    return image


def field_assets():
    source = Image.open(SOURCE / "hwamei-poses.png")
    sheet = Image.new("RGBA", (512, 192))
    poses = [
        # Source box, thorax on source, scale into a 256 x 192 frame
        ((90, 4, 744, 416), (465, 252), .32),
        ((961, 102, 1632, 437), (1330, 241), .33),
    ]
    for index, (box, pivot, scale) in enumerate(poses):
        pose = clean(source.crop(box))
        pose = pose.resize((round(pose.width * scale), round(pose.height * scale)), LANCZOS)
        x = index % 2 * 256 + 128 - round((pivot[0] - box[0]) * scale)
        y = index // 2 * 192 + 96 - round((pivot[1] - box[1]) * scale)
        sheet.alpha_composite(pose, (x, y))
    sheet.save(ART / "honey-hwamei-poses.webp", lossless=True, method=6)

    # The two paintings share a body pivot, so changing the wing pose does not move the insect.
    butterfly = Image.open(SOURCE / "butterfly-poses.png").convert("RGBA")
    alpha = butterfly.getchannel("A")
    butterfly.putalpha(alpha.point(lambda v: max(0, min(255, (v - 168) * 255 // 62))))
    wings = Image.new("RGBA", (512, 192))
    for col, (box, pivot) in enumerate([
        ((160, 40, 744, 608), (537, 455)),
        ((1320, 238, 2010, 604), (1785, 455)),
    ]):
        cropped = butterfly.crop(box)
        factor = 0.283
        frame = cropped.resize((round(cropped.width * factor), round(cropped.height * factor)), LANCZOS)
        wings.alpha_composite(frame, (256 * col + 128 - round((pivot[0] - box[0]) * factor),
                                      118 - round((pivot[1] - box[1]) * factor)))
    wings.save(ART / "honey-butterfly-poses.webp", lossless=True, method=6)

    specimens = {
        "butterfly-powder": Image.open(SOURCE / "butterfly-powder.png"),
        "hwamei-feather": Image.open(SOURCE / "hwamei-feather.png"),
    }
    for name, painting in specimens.items():
        specimen = clean(painting)
        specimen = specimen.crop(specimen.getbbox())
        specimen.thumbnail((180, 180), LANCZOS)
        icon = Image.new("RGBA", (192, 192))
        icon.alpha_composite(specimen, ((192 - specimen.width) // 2, (192 - specimen.height) // 2))
        icon.save(ART / f"honey-{name}.webp", lossless=True, method=6)


def shelf_stock():
    """Compose both pond samples on the editable shelf with its original feather plate."""
    shelf = Image.open(SOURCE / "stocked-shelf.png").convert("RGBA")
    pollen = clean(Image.open(SOURCE / "butterfly-powder.png"))
    pollen = pollen.crop(pollen.getbbox())
    for x, baseline, width in [(108, 89, 103), (42, 94, 96)]:
        mound = pollen.resize((width, round(width * pollen.height / pollen.width)), LANCZOS)
        shadow = Image.new("RGBA", (width, 7), (61, 35, 16))
        shadow.putalpha(mound.getchannel("A").resize(shadow.size, LANCZOS)
                        .point(lambda a: a // 2).filter(ImageFilter.GaussianBlur(1)))
        shelf.alpha_composite(shadow, (x + 3, baseline - 5))
        shelf.alpha_composite(mound, (x, baseline - mound.height))
    return shelf.resize((246, 58), LANCZOS)


def stock_shelf(image):
    """Overlay the stock when splitting the original 1586 × 992 panorama."""
    stock = shelf_stock()
    image.paste(stock, (237, 449), stock)


def refresh_courtyard():
    """Rebake the left-hand goods on the existing plate without re-encoding its other pixels."""
    path = ART / "honey-inner-courtyard.webp"
    image = Image.open(path).convert("RGB")
    # Interior of the shelf, in shelf-local coordinates. Keep the frame and feather dish untouched.
    goods = shelf_stock().convert("RGB").crop((16, 9, 115, 50))
    image.paste(goods, (237 + 16, 449 + 9))
    image.save(path, lossless=True, method=6)


def add_empty_pan(atlas):
    pan = Image.open(SOURCE / "petal-pan.png")
    pan.thumbnail((57, 25), LANCZOS)
    atlas.alpha_composite(pan, ((58 - pan.width) // 2, (30 - pan.height) // 2))


if __name__ == "__main__":
    field_assets()
    refresh_courtyard()
