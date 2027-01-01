import os; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
"""How wide the game really draws words: letters at a whole number of pixels,
rounded up, and each letter given whole pixels, rounded up again."""
import math, functools
from PIL import ImageFont
A=ROOT+'/TrinketHelper/art/'
@functools.lru_cache(None)
def font(f,px): return ImageFont.truetype(A+f,px)
@functools.lru_cache(None)
def adv(f,px,ch): return math.ceil(font(f,px).getlength(ch)-1e-6)
def width(text,f,size,p):            # p = screen pixels per unit; answer in units
    px=math.ceil(size*p-1e-6); return sum(adv(f,px,c) for c in text)/p
