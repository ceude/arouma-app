#!/usr/bin/env python3
"""Draws the verses of the page of words with HarfBuzz, as the artworks do:  verses.py   (needs uharfbuzz and fonttools)

The text engine of iOS puts some signs of the Mushaf (the sequential tanwin, the kasra below the name of God) in the wrong place.
The letters come from PhraseTexts.swift; the text is kept in the picture, and a test compares both."""
import json, os, re
import uharfbuzz as hb
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); FONT = ROOT + "/Engine/fonts/AmiriQuran-Regular.ttf"
LINES = {"furqan74": 2, "hujurat13": 3}; SIZE, STEP, TOP, FOOT = 100, 250, 150, 75      # hundredths of the letter size

def draw():
    t = open(ROOT + "/Core/Sources/AroumaCore/PhraseTexts.swift", encoding="utf-8").read(); f = TTFont(FONT); glyphs, order = f.getGlyphSet(), f.getGlyphOrder(); em = f["head"].unitsPerEm
    face = hb.Font(hb.Face(hb.Blob.from_file_path(FONT))); k = SIZE / em
    def shape(s):
        b = hb.Buffer(); b.add_str(s); b.direction, b.script, b.language = "rtl", "arab", "ar"; hb.shape(face, b); assert all(i.codepoint for i in b.glyph_infos), s
        return b, sum(p.x_advance for p in b.glyph_positions) * k
    def split(words, n):
        """The lines whose widest one is as short as possible."""
        if n == 1: return [" ".join(words)]
        return min(([" ".join(words[:i])] + split(words[i:], n - 1) for i in range(1, len(words) - n + 2)), key=lambda L: max(shape(x)[1] for x in L))
    verses = {i: re.search(r'id: "%s", kind: \.verse, arabic: "([^"]+)"' % i, t).group(1) for i in LINES}
    lines = {i: split(v.split(" "), LINES[i]) for i, v in verses.items()}; wide = max(shape(x)[1] for L in lines.values() for x in L) + 12
    for i, L in lines.items():
        assert " ".join(L) == verses[i]; pen = SVGPathPen(glyphs, ntos=lambda v: "%.1f" % v)
        for n, s in enumerate(L):
            b, w = shape(s); x, y = wide - 6 - w, TOP + n * STEP
            for g, p in zip(b.glyph_infos, b.glyph_positions):
                down = 12 if order[g.codepoint] == "uni06DA" else 0          # the sign for a pause stands close to its own word, not to the line above
                glyphs[order[g.codepoint]].draw(TransformPen(pen, (k, 0, 0, -k, x + p.x_offset * k, y - p.y_offset * k + down))); x += p.x_advance * k
        h = TOP + (len(L) - 1) * STEP + FOOT; d = ROOT + "/App/Resources/Assets.xcassets/verse_%s.imageset" % i; os.makedirs(d, exist_ok=True)
        open(d + "/verse.svg", "w", encoding="utf-8").write('<svg xmlns="http://www.w3.org/2000/svg" width="%.0f" height="%d" viewBox="0 0 %.0f %d"><desc>%s</desc><path d="%s"/></svg>\n' % (wide, h, wide, h, verses[i], pen.getCommands()))
        json.dump({"images": [{"filename": "verse.svg", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}, "properties": {"preserves-vector-representation": True, "template-rendering-intent": "template"}}, open(d + "/Contents.json", "w"), indent=2)
        print(i, "%.0f x %d" % (wide, h), len(L), "lines")

if __name__ == "__main__": draw()
