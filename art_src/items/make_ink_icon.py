"""Makes the ink pot's icon (the ink you gather to chart the map, Assets/Inventory/items/ink.tres), a stand-in for
Enrico to redraw, 24 x 28 pixels like the others:
  Assets/Inventory/icons/ink.png   an ink pot: a round ink belly, a short neck, a paper label, a quill leaning in it
Run:  python art_src/items/make_ink_icon.py  (needs Pillow)."""
from PIL import Image, ImageDraw

INK = (27, 26, 23, 255)
PAPER = (235, 231, 220, 255)

im = Image.new("RGBA", (24, 28), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
d.line([(19, 1), (12, 13)], fill=INK, width=2)        # the quill's shaft, leaning into the pot
d.polygon([(19, 0), (23, 2), (17, 7)], fill=INK)      # its feather
d.ellipse([2, 11, 21, 27], fill=INK)                  # the pot's round belly
d.rectangle([8, 8, 15, 12], fill=INK)                 # its neck
d.rectangle([7, 7, 16, 8], fill=INK)                  # the lip
d.rectangle([6, 17, 17, 21], fill=PAPER)              # the paper label
d.line([(8, 19), (15, 19)], fill=INK, width=1)        # a line written on it
d.point([(5, 14), (6, 13)], fill=PAPER)               # a shine on the glass
im.save("Assets/Inventory/icons/ink.png")
print("saved Assets/Inventory/icons/ink.png")
