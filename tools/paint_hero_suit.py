"""Pinta o traje a partir das texturas e dos triângulos do VRM do Gabriel."""

import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageColor, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
MODEL = ROOT / "assets/models/protagonista/protagonista.vrm"
OUTPUT = ROOT / "assets/textures/hero"
MATERIALS = {
    "Tops_01_CLOTH_01": "tops_01",
    "Tops_01_CLOTH_02": "tops_02",
    "Bottoms_01_CLOTH": "bottoms",
    "Shoes_01_CLOTH": "shoes",
    "Body_00_SKIN": "body",
}
WHITE, GOLD, NAVY, GRAPHITE, SNEAKER = range(5)
SKIN_SHADE = "#E9B7B4"  # Mesma sombra rosada da pele que o HeroLook usa no rosto.
# Cada linha reúne luz, sombra, dobra na luz e dobra na sombra.
PALETTE = [
    ("#F4F6FB", "#B7BEDD", "#9CA6C6", "#7B84A6"),
    ("#E2B33C", "#A5772B", "#A5772B", "#775523"),
    ("#1C2652", "#10163A", "#131A3B", "#0B102A"),
    ("#23273D", "#14172A", "#15192B", "#0C0F20"),
    ("#F2F2F4", "#B9BCCF", "#9298AE", "#787D98"),
]


class Vrm:
    def __init__(self, path):
        raw = path.read_bytes()
        json_size = struct.unpack_from("<I", raw, 12)[0]
        self.doc = json.loads(raw[20 : 20 + json_size])
        self.buffer = memoryview(raw)[28 + json_size :]

    def accessor(self, index):
        acc = self.doc["accessors"][index]
        view = self.doc["bufferViews"][acc["bufferView"]]
        dtype = np.dtype({5123: "<u2", 5125: "<u4", 5126: "<f4"}[acc["componentType"]])
        channels = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[acc["type"]]
        return np.ndarray(
            (acc["count"], channels), dtype=dtype, buffer=self.buffer,
            offset=view.get("byteOffset", 0) + acc.get("byteOffset", 0),
            strides=(view.get("byteStride", channels * dtype.itemsize), dtype.itemsize),
        )

    def clothing(self):
        for mesh in self.doc["meshes"]:
            for prim in mesh["primitives"]:
                mat = self.doc["materials"][prim["material"]]
                part = next((v for k, v in MATERIALS.items() if k in mat["name"]), None)
                if part is None:
                    continue
                texture = mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]
                source = self.doc["textures"][texture]["source"]
                view = self.doc["bufferViews"][self.doc["images"][source]["bufferView"]]
                start = view.get("byteOffset", 0)
                image = Image.open(io.BytesIO(self.buffer[start : start + view["byteLength"]]))
                triangles = self.accessor(prim["indices"]).reshape(-1, 3)
                pos = self.accessor(prim["attributes"]["POSITION"])[triangles]
                uv = self.accessor(prim["attributes"]["TEXCOORD_0"])[triangles]
                yield part, image.convert("RGBA"), pos, uv


def long_lines(mask, minimum):
    """Mantém cristas conexas pela extensão em pixels, inclusive nas diagonais."""
    height, width = mask.shape
    stride = width + 2
    remaining = set(np.flatnonzero(np.pad(mask, 1)).tolist())
    kept = np.zeros((height + 2) * stride, bool)
    neighbors = (-1, 1, -stride, stride, -stride-1, -stride+1, stride-1, stride+1)
    while remaining:
        component = [remaining.pop()]
        for pixel in component:
            for delta in neighbors:
                other = pixel + delta
                if other in remaining:
                    remaining.remove(other)
                    component.append(other)
        if len(component) >= minimum:
            ys, xs = np.divmod(component, stride)
            if max(np.ptp(xs), np.ptp(ys)) >= minimum:
                kept[component] = True
    return kept.reshape(height + 2, stride)[1:-1, 1:-1]


def folds(light, opaque, small, large, threshold, length):
    # A diferença de gaussianas localiza o vale. Só a crista ao longo da
    # direção de maior curvatura recebe tinta, mesmo numa dobra larga.
    image = Image.fromarray(light)
    def blur(radius):
        return np.asarray(image.filter(ImageFilter.GaussianBlur(radius)), dtype=np.int16)

    valley = blur(large) - blur(small)
    ridge = np.zeros(light.shape, bool)
    best = np.zeros(light.shape, np.int16)
    for axis in [(1, 0), (0, 1), (1, 1), (1, -1)]:
        before = np.roll(valley, axis, (0, 1))
        after = np.roll(valley, (-axis[0], -axis[1]), (0, 1))
        curvature = 2 * valley - before - after
        wins = curvature > best
        ridge[wins] = ((valley > before) & (valley >= after))[wins]
        np.maximum(best, curvature, out=best)
    return long_lines(opaque & ridge & (valley >= threshold), length)


def barycentric(triangle, x, y):
    a, b, c = triangle
    ab, ac = b - a, c - a
    det = ab[0] * ac[1] - ac[0] * ab[1]
    if abs(det) < 1e-12:
        return None
    dx, dy = x - a[0], y - a[1]
    u = (dx * ac[1] - dy * ac[0]) / det
    v = (dy * ab[0] - dx * ab[1]) / det
    return np.stack((1 - u - v, u, v), axis=-1)


def surface_pixels(positions, uvs, shape):
    """Para cada texel coberto, interpola sua posição na malha em repouso."""
    size = np.array(shape[::-1])
    for pos, uv in zip(positions, uvs):
        tri = uv * size - 0.5
        left, top = np.maximum(np.ceil(tri.min(0)).astype(int), 0)
        right, bottom = np.minimum(np.floor(tri.max(0)).astype(int), size - 1)
        if left > right or top > bottom:
            continue
        y, x = np.mgrid[top:bottom+1, left:right+1]
        weights = barycentric(tri, x, y)
        if weights is None:
            continue
        inside = weights.min(-1) >= -1e-6
        yield y[inside], x[inside], weights[inside] @ pos


def emblem():
    # Glifo original em coordenadas locais. O contorno pertence ao numeral.
    image = Image.new("L", (256, 256))
    draw = ImageDraw.Draw(image)
    for flip in (False, True):
        bracket = [(55, 18), (13, 18), (13, 237), (55, 237),
                   (55, 221), (27, 221), (27, 34), (55, 34)]
        draw.polygon([(255-x if flip else x, y) for x, y in bracket], fill=GOLD+1)
    one = [(79, 91), (123, 42), (150, 42), (150, 186), (171, 186),
           (171, 209), (92, 209), (92, 186), (114, 186), (114, 89), (93, 108)]
    draw.line(one + one[:1], fill=NAVY+1, width=13, joint="curve")
    draw.polygon(one, fill=GOLD+1)
    return np.asarray(image)


def place_emblem(regions, ink, pos, uv, center, width, height, front):
    # +X é a esquerda do personagem e +Z aponta para a frente neste VRM.
    # Nas costas invertemos X para que o número seja legível pela câmera.
    cx, cy = center
    sign = 1 if front else -1
    visible = ((pos[:, :, 2] * sign > 0).any(1)
               & (pos[:, :, 0].max(1) >= cx-width/2) & (pos[:, :, 0].min(1) <= cx+width/2)
               & (pos[:, :, 1].max(1) >= cy-height/2) & (pos[:, :, 1].min(1) <= cy+height/2))
    stamp = emblem()
    marks = np.zeros(regions.shape, np.uint8)
    for ys, xs, xyz in surface_pixels(pos[visible], uv[visible], regions.shape):
        s = ((xyz[:, 0] - cx) * sign / width + 0.5) * 256
        t = (0.5 - (xyz[:, 1] - cy) / height) * 256
        inside = (s >= 0) & (s < 256) & (t >= 0) & (t < 256) & (xyz[:, 2]*sign > 0)
        marks[ys[inside], xs[inside]] = stamp[t[inside].astype(int), s[inside].astype(int)]
    # Sangria de um texel em cada ilha impede um risco branco na emenda.
    marks = np.asarray(Image.fromarray(marks).filter(ImageFilter.MaxFilter(3)))
    covered = marks != 0
    regions[covered] = marks[covered] - 1
    ink[covered] = False
    label = "Peito esquerdo" if front else "Costas"
    for xyz, tri_uv in zip(pos[visible], uv[visible]):
        weights = barycentric(xyz[:, :2], cx, cy)
        if weights is not None and weights.min() >= -0.005 and (weights @ xyz)[2]*sign > 0:
            print(f"{label}: UV {np.round(weights @ tri_uv, 5)}, 3D (m) {np.round(weights @ xyz, 5)}")


def paint(part, image, pos, uv):
    rgb = np.asarray(image, dtype=np.int16)
    red, green, blue, alpha = rgb.transpose(2, 0, 1)
    opaque = alpha > 100
    light = np.array(image.convert("L"))
    base = {"tops_01": WHITE, "tops_02": NAVY, "bottoms": GRAPHITE, "shoes": SNEAKER, "body": NAVY}[part]
    regions = np.full(light.shape, base, np.uint8)
    dark = np.zeros(light.shape, bool)
    if part == "tops_01":
        cyan = (green-red > 35) & (blue-red > 55)
        light[cyan] = 234  # Apaga a marca antiga antes de extrair suas vizinhanças.
        grey = (blue > red + 8) & ~cyan
        regions[grey] = NAVY
        dark = (light < 213) & ~grey
        ink = folds(light, opaque, 1, 8, 7, 23)
        # A máscara alfa delimita as peças recortadas inclusive na lapela.
        interior = np.asarray(image.getchannel("A").filter(ImageFilter.MinFilter(17)))
        trim = opaque & (interior < 100)
        regions[trim] = GOLD
        dark[trim] = False
        ink[trim] = False
        ink |= dark
        place_emblem(regions, ink, pos, uv, (0, 1.20), 0.212, 0.146, False)
        # O "[1]" do peito vai na camiseta (textura do corpo): a jaqueta fica aberta.
    elif part == "tops_02":
        regions[red > blue] = WHITE  # O verso das mangas ainda é tecido da jaqueta.
        ink = folds(light, opaque, 1, 8, 8, 25)
    elif part == "bottoms":
        # Amplifica a pequena faixa de luminância da sarja antes dos borrões.
        light = np.minimum(light.astype(np.uint16)*4, 255).astype(np.uint8)
        seams = folds(light, opaque, 0.65, 3.5, 9, 14)
        creases = folds(light, opaque, 2, 12, 13, 24)
        ink = seams | creases | ((light < 72) & opaque)
    elif part == "body":
        paint_body(image, light, opaque)
        return
    else:
        for ys, xs, xyz in surface_pixels(pos, uv, regions.shape):
            sole = xyz[:, 1] < 0.038
            regions[ys[sole], xs[sole]] = NAVY
        ink = folds(light, opaque, 0.6, 3, 5, 6)
        triangle = (light > 133) & opaque
        regions[triangle] = GOLD
        ink[triangle] = False

    for index, suffix in enumerate(("base", "shade")):
        palette = np.array([[ImageColor.getrgb(row[index]), ImageColor.getrgb(row[index+2])]
                            for row in PALETTE], dtype=np.uint8)
        result = Image.fromarray(palette[regions, ink.astype(int)])
        result.putalpha(image.getchannel("A"))
        result.save(OUTPUT / f"{part}_{suffix}.png")


def paint_body(image, light, opaque):
    """Camiseta azul-marinho com o "[1]" dourado no peito; a pele fica como está."""
    rgb = np.asarray(image.convert("RGB"), dtype=np.int16)
    red, green, blue = rgb.transpose(2, 0, 1)
    cyan = (green - red > 35) & (blue - red > 55) & opaque
    # Cinza-azulado da camiseta: pouca saturação, tom médio, azul acima do vermelho.
    shirt = (opaque & (np.ptp(rgb, axis=2) < 48) & (blue > red + 4)
             & (light > 85) & (light < 215)) | cyan
    shirt = np.asarray(Image.fromarray(shirt).filter(ImageFilter.MaxFilter(3))) & opaque
    light[cyan] = int(np.median(light[shirt & ~cyan]))
    ink = folds(light, opaque, 1, 8, 6, 20) & shirt
    regions = np.full(light.shape, NAVY, np.uint8)
    # O emblema sobe para o meio do peito, na altura do antigo estampado e maior que
    # ele: com a jaqueta aberta, só o centro da camiseta aparece inteiro. A frente do
    # tronco é simétrica em torno de u = 0,5 (o decote fica ali).
    ys, xs = np.nonzero(cyan)
    if len(xs):
        cx, cy = light.shape[1] / 2, (ys.min() + ys.max()) / 2
        size = int(max(np.ptp(xs), np.ptp(ys)) * 2.4)
        stamp = np.asarray(Image.fromarray(emblem()).resize((size, size), Image.NEAREST))
        top, left = int(cy - size / 2), int(cx - size / 2)
        window = regions[top:top+size, left:left+size]
        marks = stamp[:window.shape[0], :window.shape[1]]
        window[marks != 0] = marks[marks != 0] - 1
        ink[top:top+size, left:left+size][marks != 0] = False
        print(f"Peito (camiseta): UV {np.round([cx / light.shape[1], cy / light.shape[0]], 4)}, {size} px")
    skin_shade = np.array(ImageColor.getrgb(SKIN_SHADE)) / 255.0
    for index, suffix in enumerate(("base", "shade")):
        palette = np.array([[ImageColor.getrgb(row[index]), ImageColor.getrgb(row[index+2])]
                            for row in PALETTE], dtype=np.uint8)
        out = rgb * (skin_shade if suffix == "shade" else 1.0)
        out = np.where(shirt[..., None], palette[regions, ink.astype(int)], out)
        result = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))
        result.putalpha(image.getchannel("A"))
        result.save(OUTPUT / f"body_{suffix}.png")


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for part, image, pos, uv in Vrm(MODEL).clothing():
        paint(part, image, pos, uv)
    cap = Image.new("RGB", (256, 256))
    draw = ImageDraw.Draw(cap)
    draw.rectangle((0, 66, 255, 79), fill="#C5D5FF")
    draw.rectangle((0, 68, 255, 73), fill="#FFFFFF")
    cap.save(OUTPUT / "hair_matcap.png")


if __name__ == "__main__":
    main()
