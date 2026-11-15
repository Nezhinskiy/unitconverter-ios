#!/usr/bin/env python3
"""
Generates the iOS app icon artwork from the original launcher art.

The icon is composed from:
  - the faceted blue background of the Android adaptive icon (ic_launcher_background.xml),
  - the red/blue arrows of arrows-source.svg (the original launcher artwork), and
  - a long diagonal shadow, like the one in the Android adaptive icon foreground.

Three variants are produced, for the appearances that iOS 18+ supports:
  - AppIcon.png        default (light) appearance, fully opaque
  - AppIcon-Dark.png   dark appearance: arrows on a transparent background
  - AppIcon-Tinted.png tinted appearance: grayscale arrows on a transparent background

Requires Inkscape (https://inkscape.org). Usage:
  python3 art/make_icons.py
"""
import os
import re
import subprocess
import sys

ART_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(ART_DIR)
ICON_SET_DIR = os.path.join(ROOT_DIR, "ConvertMe", "Assets.xcassets", "AppIcon.appiconset")
ABOUT_IMAGE_DIR = os.path.join(ROOT_DIR, "ConvertMe", "Assets.xcassets", "AboutIcon.imageset")
INKSCAPE = os.environ.get("INKSCAPE", "/Applications/Inkscape.app/Contents/MacOS/inkscape")

SIZE = 1024
# Visual bounding box of the arrows in arrows-source.svg (from `inkscape --query-all`).
ARROWS_BBOX = (2.99212, 4.70614, 42.2606, 38.0306)
ARROWS_WIDTH = 610.0
ARROWS_CENTER = (500.0, 500.0)

# Background of the Android adaptive icon: a 256x256 viewport, of which the launcher shows the
# middle 2/3 (72dp out of 108dp).
BACKGROUND = """
<g transform="scale({scale}) translate({offset},{offset})">
  <path d="M-2.5,-1.86h260.71v261.43h-260.71z" fill="#5493ff"/>
  <path d="M-12.6,101.21l318.25,50.21l-25.29,161.15l-318.25,-50.21z" fill="#3973ff"/>
  <path d="M279.89,-31.62l149.69,144.16l-149.68,155.42l-149.69,-144.16z" fill="#4280ff"/>
</g>
""".format(scale=SIZE / (256 * 72 / 108), offset=-(256 * 18 / 108))


def read_arrows():
    with open(os.path.join(ART_DIR, "arrows-source.svg"), encoding="utf-8") as f:
        svg = f.read()
    defs = re.search(r"<defs.*?</defs>", svg, re.S).group(0)
    layer = re.search(r'<g\s+id="layer1".*</g>', svg, re.S).group(0)
    # Remove the editor-specific elements, which aren't valid without their namespaces.
    defs = re.sub(r"<inkscape:perspective.*?/>", "", defs, flags=re.S)
    layer = re.sub(r'\s(inkscape|sodipodi):[\w-]+="[^"]*"', "", layer)
    defs = re.sub(r'\s(inkscape|sodipodi):[\w-]+="[^"]*"', "", defs)
    return defs, layer.replace('id="layer1"', 'id="arrows"', 1)


def arrows_transform():
    # Like the Android launcher icon, the arrows are rotated by 180 degrees relative to the source
    # artwork, so that the blue arrow is at the top.
    x, y, w, h = ARROWS_BBOX
    return "translate({:.3f},{:.3f}) rotate(180) scale({:.5f}) translate({:.5f},{:.5f})".format(
        ARROWS_CENTER[0], ARROWS_CENTER[1], ARROWS_WIDTH / w, -(x + w / 2), -(y + h / 2))


def long_shadow(length=600, step=1, opacity=0.22):
    uses = "\n".join(
        '<use xlink:href="#placedArrows" x="{0}" y="{0}"/>'.format(i) for i in range(step, length, step))
    return """
<g mask="url(#shadowFade)" opacity="{opacity}">
  <g filter="url(#silhouette)">
    {uses}
  </g>
</g>
""".format(opacity=opacity, uses=uses)


def build_svg(variant):
    defs, layer = read_arrows()
    extra_defs = """
<defs>
  <filter id="silhouette" filterUnits="userSpaceOnUse" x="0" y="0" width="{s}" height="{s}">
    <feColorMatrix type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 1 0"/>
  </filter>
  <filter id="grayscale" filterUnits="userSpaceOnUse" x="0" y="0" width="{s}" height="{s}">
    <feColorMatrix type="saturate" values="0"/>
    <feComponentTransfer>
      <feFuncR type="linear" slope="1.25" intercept="0.05"/>
      <feFuncG type="linear" slope="1.25" intercept="0.05"/>
      <feFuncB type="linear" slope="1.25" intercept="0.05"/>
    </feComponentTransfer>
  </filter>
  <linearGradient id="shadowFadeGradient" gradientUnits="userSpaceOnUse" x1="420" y1="420" x2="1024" y2="1024">
    <stop offset="0" stop-color="#fff" stop-opacity="1"/>
    <stop offset="1" stop-color="#fff" stop-opacity="0"/>
  </linearGradient>
  <mask id="shadowFade" maskUnits="userSpaceOnUse" x="0" y="0" width="{s}" height="{s}">
    <rect width="{s}" height="{s}" fill="url(#shadowFadeGradient)"/>
  </mask>
  <g id="placedArrows" transform="{t}">{layer}</g>
</defs>
""".format(s=SIZE, t=arrows_transform(), layer=layer)

    if variant == "light":
        body = BACKGROUND + long_shadow() + '<use xlink:href="#placedArrows"/>'
    elif variant == "dark":
        body = '<use xlink:href="#placedArrows"/>'
    elif variant == "tinted":
        body = '<g filter="url(#grayscale)"><use xlink:href="#placedArrows"/></g>'
    else:
        raise ValueError(variant)

    return """<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
     width="{s}" height="{s}" viewBox="0 0 {s} {s}">
{defs}
{extra_defs}
{body}
</svg>
""".format(s=SIZE, defs=defs, extra_defs=extra_defs, body=body)


def export(svg_path, png_path, opaque, size=SIZE):
    args = [INKSCAPE, svg_path, "--export-type=png", "--export-filename=" + png_path,
            "--export-width={}".format(size), "--export-height={}".format(size), "--export-area-page"]
    if opaque:
        # The App Store requires the default app icon to have no alpha channel.
        args += ["--export-png-color-mode=RGB_8", "--export-background=#5493ff",
                 "--export-background-opacity=1"]
    subprocess.run(args, check=True, stderr=subprocess.DEVNULL)


def main():
    if not os.path.exists(INKSCAPE):
        sys.exit("Inkscape not found; set the INKSCAPE environment variable to its executable.")
    os.makedirs(ICON_SET_DIR, exist_ok=True)
    os.makedirs(ABOUT_IMAGE_DIR, exist_ok=True)
    outputs = {"light": "AppIcon.png", "dark": "AppIcon-Dark.png", "tinted": "AppIcon-Tinted.png"}
    for variant, name in outputs.items():
        svg_path = os.path.join(ART_DIR, "AppIcon-{}.svg".format(variant))
        with open(svg_path, "w", encoding="utf-8") as f:
            f.write(build_svg(variant))
        export(svg_path, os.path.join(ICON_SET_DIR, name), opaque=(variant == "light"))
        print("Wrote", name)
    # A smaller copy of the icon, for showing in the About screen.
    export(os.path.join(ART_DIR, "AppIcon-light.svg"),
           os.path.join(ABOUT_IMAGE_DIR, "AboutIcon.png"), opaque=True, size=360)
    print("Wrote AboutIcon.png")


if __name__ == "__main__":
    main()
