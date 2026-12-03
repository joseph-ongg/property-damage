"""Generate the gameplay team's pixel sprites for the two-map playtest."""
from pathlib import Path

from PIL import Image, ImageDraw

GAMEPLAY = Path(__file__).resolve().parents[1]
ROOM = GAMEPLAY / "msd" / "art"
ART = GAMEPLAY / "art"
GARDEN = GAMEPLAY / "garden"


def sprite(rows, palette, destination):
    image = Image.new("RGBA", (len(rows[0]), len(rows)))
    for y, row in enumerate(rows):
        assert len(row) == image.width
        for x, pixel in enumerate(row):
            if pixel != ".":
                image.putpixel((x, y), (*bytes.fromhex(palette[pixel]), 255))
    save_double(image, destination)


def save_double(image, destination):
    image.resize((image.width * 2, image.height * 2), Image.Resampling.NEAREST).save(destination)


def generate():
    sprite([
        ".....so...",
        "....oso...",
        "...ooso...",
        ".oooorrro.",
        "orhhrrdddo",
        "orhrrrdddo",
        "orrrrddddo",
        ".ordddddo.",
        ".ordodddo.",
        "..oo.ooo..",
    ], {"o": "402734", "s": "619649", "r": "ce514c", "d": "963646", "h": "fa8973"}, GARDEN / "apple.png")
    sprite([
        "....oo....",
        "...orho...",
        "...orro...",
        "..orrhro..",
        ".oooroooo.",
        "..osksko..",
        "..owwwwo..",
        ".obwwwwbo.",
        ".obbbbubo.",
        "..oo..oo..",
    ], {"o": "302c3f", "r": "b04a43", "h": "ef8164", "s": "efbb91",
        "k": "513342", "w": "e6e1ce", "b": "486d7b", "u": "74a1a3"}, GARDEN / "gnome.png")
    sprite([
        ".....oo...",
        "....oho...",
        "...ohso...",
        "...osso..o",
        "..oosdoohs",
        "osssdhssso",
        ".ooossoo..",
        "....oso...",
        "....oso...",
        "....oo....",
    ], {"o": "2b3545", "s": "8499a7", "d": "465a72", "h": "e1eff0"}, ART / "shuriken.png")
    sprite([
        "......osho",
        "....ossho.",
        "..odsho...",
        ".odhoo.sho",
        "odo..ssho.",
        "o..osho...",
        "..odo...oo",
        "..o...osho",
        "....odho..",
        "...ooo....",
    ], {"o": "343646", "s": "919baa", "d": "656b80", "h": "e7dedb"}, ART / "wolf_slash.png")
    sprite([
        "..d..d....",
        "..h..h....",
        ".oooooo...",
        ".olllso...",
        ".olssso...",
        ".ossosoo..",
        "..ooo.co..",
        "......oco.",
        ".......oco",
    ], {"o": "29313e", "d": "ab8154", "h": "f0c489", "l": "9babb5",
        "s": "657382", "c": "526275"}, ROOM / "fan_plug.png")

    debris = Image.new("RGBA", (30, 19))
    draw = ImageDraw.Draw(debris)
    # The same terracotta and green palette as the intact plant.
    draw.polygon([(0, 16), (8, 14), (18, 13), (29, 16), (29, 18), (0, 18)], fill="#302b30")
    draw.polygon([(5, 15), (8, 10), (15, 9), (16, 4), (21, 0), (24, 3),
                  (23, 10), (21, 14), (16, 17), (6, 17)], fill="#4b302f")
    draw.polygon([(15, 9), (17, 4), (21, 1), (23, 3), (21, 11), (19, 14),
                  (14, 15)], fill="#ae6249")
    draw.line([(16, 8), (18, 4), (21, 2)], fill="#ec9b68", width=2)
    draw.line([(18, 12), (20, 7), (22, 6)], fill="#6d4038")
    draw.polygon([(2, 11), (5, 8), (8, 8), (11, 10), (15, 10), (16, 12),
                  (12, 15), (8, 15), (5, 13), (2, 13)], fill="#34513a")
    draw.line([(3, 11), (6, 10), (9, 11), (13, 12)], fill="#819944", width=2)
    draw.polygon([(0, 17), (3, 13), (7, 15), (7, 17)], fill="#c47854")
    draw.polygon([(21, 17), (24, 11), (27, 13), (29, 17)], fill="#a75b47")
    draw.line([(24, 12), (27, 14)], fill="#e8a072")
    save_double(debris, ROOM / "broken_plant.png")

    painting = Image.new("RGBA", (33, 24))
    draw = ImageDraw.Draw(painting)
    draw.rectangle((0, 0, 32, 23), fill="#342b35")
    draw.rectangle((1, 1, 31, 22), fill="#ae7a55")
    draw.line([(2, 21), (2, 2), (30, 2)], fill="#ebbe83")
    draw.rectangle((3, 3, 29, 20), fill="#45677b")
    draw.ellipse((22, 5, 26, 9), fill="#f4d38a")
    draw.polygon([(3, 17), (11, 8), (17, 13), (22, 11), (29, 16), (29, 20), (3, 20)], fill="#829298")
    draw.polygon([(3, 19), (9, 16), (14, 18), (22, 14), (29, 18), (29, 20), (3, 20)], fill="#4b6b67")
    draw.line([(5, 19), (12, 19)], fill="#8bb09a")
    save_double(painting, ROOM / "framed_landscape.png")

    microwave = Image.new("RGBA", (20, 12))
    draw = ImageDraw.Draw(microwave)
    draw.rectangle((0, 0, 19, 11), fill="#2c363e")
    draw.rectangle((1, 1, 18, 10), fill="#77868b")
    draw.rectangle((2, 2, 14, 9), fill="#39464b")
    draw.rectangle((3, 3, 13, 8), fill="#242d35")
    draw.line([(3, 8), (13, 8)], fill="#686965")
    draw.line([(4, 3), (11, 3)], fill="#b09a6c")
    draw.rectangle((16, 3, 17, 4), fill="#26363b")
    draw.line([(16, 7), (17, 7)], fill="#abb5b1")
    save_double(microwave, ROOM / "microwave_open.png")


if __name__ == "__main__":
    generate()
