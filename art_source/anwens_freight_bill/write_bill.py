"""Ink the two hands on Bram's freight bill and cook the folded sheet for C01."""
from pathlib import Path
import math
import shutil
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"
FONTS = Path("/usr/share/fonts/truetype/liberation")


def paper_atlas():
    width, height = 512, 352
    rng = np.random.default_rng(461)
    y, x = np.mgrid[:height, :width]
    depth = np.minimum(np.minimum(x, width-1-x), np.minimum(y, height-1-y))
    # The fibres run across the fold. Edges have picked up a little road dirt.
    fibers = rng.normal(0, 1.25, height)[:, None] + 1.25*np.sin(y*0.88+x*.009)
    shade = fibers + rng.normal(0, 1.25, (height,width)) - 10*np.exp(-depth/11.)
    shade += 2.3*np.sin(x*.016+y*.028) - 7*np.exp(-((y-height*.52)/2.3)**2)
    sheet = np.clip(np.array([214,199,165]) + shade[:,:,None], 0, 255).astype("uint8")
    front = Image.fromarray(sheet)
    back = Image.fromarray((sheet.astype(float)*[.98,.973,.96]).astype("uint8"))
    font = ImageFont.truetype(str(FONTS / "LiberationSerif-Italic.ttf"), 44)
    addition = ImageFont.truetype(str(FONTS / "LiberationSerif-Regular.ttf"), 29)
    pen = ImageDraw.Draw(front)
    def line(at, words, nib, ink, slant):
        px, py = at
        for i, letter in enumerate(words):
            tilt = math.sin(i * 1.17) * .9 + math.sin(i*.28)*1.3
            pen.text((px, py+tilt), letter, font=nib, fill=ink, anchor="ls")
            px += nib.getlength(letter) + slant
    line((41,70), "Salt barrels", font, (77,60,44), -.5)
    line((41,123), "Iron fittings", font, (77,60,44), -.5)
    line((41,180), "Shrine feathers", font, (77,60,44), -.5)
    for baseline, marks in ((68,2),(122,1),(177,6)):
        for i in range(marks):
            at = 351+i*10+.4*(i%2)
            pen.line([(at,baseline),(at+6+(i%2),baseline-19)],fill=(89,69,53),width=2)
    # The last hand is smaller and less slanted; the space below stays unsigned.
    line((64,259), "1 sack of recovered metal", addition, (96,74,63), -.45)
    atlas = Image.new("RGB", (width*2,height))
    atlas.paste(front)
    atlas.paste(back,(width,0))
    return atlas


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="anwen-freight-") as directory:
        texture = Path(directory) / "bill.webp"
        paper_atlas().save(texture, quality=89, method=6)
        subprocess.run([shutil.which("godot") or "godot", "--headless", "--audio-driver", "Dummy",
                        "--path", str(GAME), "--script", str(HERE/"bake_bill.gd"), "--", str(texture)], check=True)
