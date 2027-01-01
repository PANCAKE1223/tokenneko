"""Split the original pixel art into independently animated native layers."""
import re
from pathlib import Path

html = Path(__file__).with_name("pet.html").read_text()
out = Path("build")
out.mkdir(exist_ok=True)


def sprite(name):
    return html.split(f'<svg id="{name}"', 1)[1].split("</svg>", 1)[0]


def group(svg, name):
    return svg.split(f'<g id="{name}"', 1)[1].split(">", 1)[1].split("</g>", 1)[0]


def emit(name, size, fragment):
    paths = "".join(re.findall(r"<path [^>]+/>", fragment))
    assert paths, name
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{size*8}" height="{size*8}" viewBox="0 0 {size} {size}">{paths}</svg>'
    (out / (name + ".svg")).write_text(svg)


big = sprite("sprite")
emit("ear", 31, group(big, "rightEar"))
emit("eyes", 31, group(big, "eyes"))
emit("feet", 31, big.rsplit("</g>", 1)[1])
emit("body", 31, big.split('<g id="rightEar"')[0] + big.split("</g>", 1)[1].split('<g id="eyes"')[0])
small = sprite("kitten")
emit("cat", 20, small.split('<g id="kitEar"')[0] + small.split("</g>", 1)[1].split('<g id="kitEyes"')[0])
emit("catEar", 20, group(small, "kitEar"))
dots = group(small, "kitEyes").split('<path id="rightDot"')
emit("leftEye", 20, dots[0])
emit("rightEye", 20, "<path " + dots[1])
emit("wink", 20, small.split("</g>")[-1].replace('opacity="0"', ''))
