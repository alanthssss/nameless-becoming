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


def guard_atlas(name, eye_centers, eye_on_frame, scale):
    """Hold the near eye steady as the wings change silhouette."""
    sheet = clean(Image.open(SOURCE / f"{name}-poses.png"))
    half = sheet.width // 2
    atlas = Image.new("RGBA", (512, 192))
    for index, (eye_x, eye_y) in enumerate(eye_centers):
        half_sheet = sheet.crop((index * half, 0, (index + 1) * half, sheet.height))
        left, top, right, bottom = half_sheet.getbbox()
        pose = half_sheet.crop((left, top, right, bottom))
        pose = pose.resize((round(pose.width * scale), round(pose.height * scale)), LANCZOS)
        x = eye_on_frame[0] - round((eye_x - index * half - left) * scale)
        y = eye_on_frame[1] - round((eye_y - top) * scale)
        if x < 0 or y < 0 or x + pose.width > 256 or y + pose.height > 192:
            raise ValueError(f"{name} pose {index} exceeds its frame")
        atlas.alpha_composite(pose, (index * 256 + x, y))
    atlas.save(ART / f"honey-{name}-poses.webp", lossless=True, method=6)


def field_assets():
    guard_atlas("butterfly", [(520, 542), (1322, 535)], (162, 103), .261)
    guard_atlas("hwamei", [(743, 292), (1725, 314)], (189, 94), .262)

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
