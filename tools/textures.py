"""Makes the tiling material textures in godot/art/materials. Needs numpy and Pillow.

Run: python3 tools/textures.py
Every texture is generated here from noise, so there is no third-party artwork.
Each material has a colour map, a normal map (_n) and a roughness map (_r).
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "../godot/art/materials")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(12)


def noise(n, scale, stretch=(1, 1), falloff=1.6):
    """Tiling noise from filtered white noise, 0 to 1. Larger scale is coarser."""
    fy = np.fft.fftfreq(n)[:, None] * n * stretch[1]
    fx = np.fft.fftfreq(n)[None, :] * n * stretch[0]
    f = np.hypot(fx, fy)
    top = n / scale
    spec = np.fft.fft2(rng.standard_normal((n, n))) * np.exp(-(f / top) ** 2) / np.maximum(f, 1) ** (falloff - 1)
    spec[0, 0] = 0
    out = np.fft.ifft2(spec).real
    return np.clip(out / out.std() * .2 + .5, 0, 1)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return np.array(a) * (1 - t) + np.array(b) * t


def save(name, colour, height, rough, depth):
    dx = (np.roll(height, 1, 1) - np.roll(height, -1, 1)) * depth
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * depth
    size = np.sqrt(dx * dx + dy * dy + 1)
    normal = np.stack([dx / size * .5 + .5, dy / size * .5 + .5, .5 / size + .5], -1)
    for kind, data in [("", colour), ("_n", normal), ("_r", np.repeat(np.clip(rough, 0, 1)[..., None], 3, -1))]:
        Image.fromarray((np.clip(data, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/{name}{kind}.jpg", quality=90)


def cells(n, rows, cols, shift, gap):
    """Running-bond layout: an id for each block and a mask that is 0 in the joints."""
    y, x = np.mgrid[0:n, 0:n]
    row = y * rows // n
    sx = (x + row * shift * n / cols) % n
    col = (sx * cols // n).astype(int)
    ex = np.minimum(sx % (n / cols), n / cols - sx % (n / cols))
    ey = np.minimum(y % (n / rows), n / rows - y % (n / rows))
    return row * cols + col, np.clip(np.minimum(ex, ey) / gap, 0, 1)


def wood(n, rows, cols, dark, light, name, gap=1.6):
    ident, joint = cells(n, rows, cols, .37, gap) if rows else (np.zeros((n, n), int), np.ones((n, n)))
    count = ident.max() + 1
    broad = noise(n, 26, (1, .14) if rows else (.14, 1))
    fine = noise(n, 2.2, (1, .045) if rows else (.045, 1), 1.1)
    roll = rng.integers(0, n, (count, 2))
    y, x = np.mgrid[0:n, 0:n]
    broad = broad[(y + roll[ident, 0]) % n, (x + roll[ident, 1]) % n]
    fine = fine[(y + roll[ident, 0]) % n, (x + roll[ident, 1]) % n]
    rings = .5 + .5 * np.sin(broad * 46)
    tone = rng.uniform(-.16, .16, count)[ident] if rows else 0
    t = np.clip(.5 + (broad - .5) * .55 + (rings - .5) * .2 + (fine - .5) * .62 + tone, 0, 1)
    colour = mix(dark, light, t) * (.35 + .65 * joint)[..., None]
    save(name, colour, fine * .25 + joint * .8, .42 + (1 - t) * .18 + (1 - joint) * .4, 1.3)


N = 1024
wood(N, 8, 2, (.30, .19, .11), (.66, .48, .31), "oak")
wood(512, 0, 0, (.115, .058, .032), (.33, .19, .11), "walnut")

# Terrazzo in large slabs: chips of stone in pale cement.
ident, joint = cells(N, 2, 2, 0, 2.2)
base = mix((.70, .68, .64), (.79, .77, .73), noise(N, 90))
chips = np.zeros((N, N))
y, x = np.mgrid[0:N, 0:N]
for size, count in [(9, 900), (5, 2600), (3, 5200)]:
    for cx, cy, r, a, s, c in zip(rng.uniform(0, N, count), rng.uniform(0, N, count), rng.uniform(.5, 1, count) * size,
                                  rng.uniform(0, 3.14, count), rng.uniform(.5, 1, count), rng.integers(0, 4, count)):
        k = int(size) + 2
        yy, xx = np.mgrid[int(cy) - k:int(cy) + k, int(cx) - k:int(cx) + k]
        u, v = xx - cx, yy - cy
        p, q = u * np.cos(a) + v * np.sin(a), (v * np.cos(a) - u * np.sin(a)) / s
        inside = np.abs(p) + np.abs(q) * .8 + np.maximum(abs(p), abs(q)) < r * 1.5
        base[yy[inside] % N, xx[inside] % N] = [(.38, .37, .36), (.60, .42, .32), (.88, .86, .82), (.50, .53, .52)][c]
save("terrazzo", base * (.55 + .45 * joint)[..., None], joint, .24 + .08 * noise(N, 30) + (1 - joint) * .4, .9)

# Cut pile carpet, grey so that it can be tinted.
pile = noise(512, 2.1, falloff=1)
save("carpet", mix((.50, .50, .50), (.98, .98, .98), pile * .7 + noise(512, 70) * .3), pile, np.full((512, 512), .97), 2.4)

# Polished concrete.
blot, grit = noise(N, 120), noise(N, 2, falloff=1)
save("concrete", mix((.40, .40, .395), (.62, .615, .60), blot * .8 + grit * .2), grit * .3 + blot, .38 + blot * .25, .5)

# Painted plaster, near white so that it can be tinted.
roller = noise(512, 4)
save("plaster", mix((.93, .93, .93), (1, 1, 1), noise(512, 60)), roller, .86 + .1 * (roller - .5), .55)

# London stock brick in running bond.
ident, joint = cells(N, 16, 5, .5, 5)
tone = rng.uniform(0, 1, ident.max() + 1)[ident]
grit = noise(N, 3)
brick = mix((.36, .17, .12), (.62, .36, .24), np.clip(tone * .6 + grit * .3 + noise(N, 40) * .2, 0, 1))
solid = np.clip(joint * 1.6 - .5, 0, 1)
save("brick", mix((.60, .57, .52), (0, 0, 0), np.zeros((N, N))) * (1 - solid[..., None]) + brick * solid[..., None],
     solid + grit * .35, .88 + .1 * grit, 2.2)

# Street paving.
ident, joint = cells(N, 6, 4, .5, 4)
tone = rng.uniform(-.1, .1, ident.max() + 1)[ident]
grit = noise(N, 2.5)
save("paving", mix((.30, .305, .31), (.50, .50, .49), np.clip(noise(N, 60) * .6 + grit * .4 + tone, 0, 1)) * (.45 + .55 * joint)[..., None],
     joint + grit * .3, .85 + grit * .1, 1.5)

# Road surface.
grit = noise(512, 2, falloff=1)
save("asphalt", mix((.17, .17, .175), (.33, .33, .33), grit * .8 + noise(512, 60) * .2), grit, np.full((512, 512), .93), 1.6)

# Lawn.
blade = noise(N, 2, falloff=1)
save("grass", mix((.11, .17, .06), (.31, .40, .17), np.clip(blade * .8 + noise(N, 50) * .2, 0, 1)), blade, np.full((N, N), .95), 2.5)

# Fine moulded texture for plastics and painted metal.
skin = noise(256, 3)
save("skin", np.ones((256, 256, 3)), skin, np.ones((256, 256)) * .5, .5)
