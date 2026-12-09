#!/usr/bin/env python3
"""Combate Argentino · Sprites provisorios dibujados por código.

Cada luchador es un esqueleto (piernas, torso, brazos, cabeza) con colores y accesorios propios.
Las poses se definen con ángulos, así que todos los personajes comparten las mismas animaciones.

OJO: los sprites del juego ahora salen de tools/importar_hoja.py. Correr este script los reemplaza por los provisorios.

Uso:  python3 tools/generar_sprites.py            (genera PNG en assets/sprites/fighters/<id>/<anim>/<n>.png)
      python3 tools/generar_sprites.py --hoja     (además arma una hoja de vista previa en tools/hoja_sprites.png)
      python3 tools/generar_sprites.py --escenas  (además reescribe scenes/fighters/<id>/<id>.tscn)
"""
import math
import os
import sys

from PIL import Image, ImageDraw

W, H = 64, 64          # tamaño de cada cuadro (en Godot se escala x4 con filtro "nearest")
GROUND = 62            # y del piso (deja 1 px para el contorno)
CX = 30                # x de la cadera (mira a la derecha: deja lugar adelante para el golpe)
OUTLINE = (24, 18, 28, 255)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'sprites', 'fighters')


def rgb(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (c[3],)


def P(ang, ln):
    """Vector de largo ln; ángulo 0 = hacia abajo, positivo = hacia adelante (derecha)."""
    a = math.radians(ang)
    return (math.sin(a) * ln, math.cos(a) * ln)


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


# ---------------------------------------------------------------- poses
# th/sh: muslo/canilla (f = pierna de adelante, b = de atrás) · ua/fa: brazo/antebrazo · lean: inclinación del torso
GUARD = dict(f_ua=35, f_fa=155, b_ua=15, b_fa=150)
POSES = {
    'idle': [
        dict(f_th=14, f_sh=-2, b_th=-14, b_sh=2, lean=4, drop=0, **GUARD),
        dict(f_th=16, f_sh=-6, b_th=-12, b_sh=-2, lean=4, drop=1, f_ua=33, f_fa=150, b_ua=13, b_fa=145),
    ],
    'walk': [
        dict(f_th=24, f_sh=4, b_th=-20, b_sh=-8, lean=6, drop=0, **GUARD),
        dict(f_th=6, f_sh=-14, b_th=2, b_sh=-24, lean=6, drop=-1, **GUARD),
        dict(f_th=-20, f_sh=-8, b_th=24, b_sh=4, lean=6, drop=0, **GUARD),
        dict(f_th=2, f_sh=-24, b_th=6, b_sh=-14, lean=6, drop=-1, **GUARD),
    ],
    'crouch': [
        dict(f_th=75, f_sh=-15, b_th=35, b_sh=-60, lean=22, drop=0, f_ua=55, f_fa=165, b_ua=35, b_fa=160),
    ],
    'jump': [
        dict(f_th=60, f_sh=-30, b_th=20, b_sh=-60, lean=8, drop=0, lift=8, f_ua=60, f_fa=170, b_ua=-30, b_fa=40),
    ],
    'attack': [
        dict(f_th=18, f_sh=-4, b_th=-18, b_sh=0, lean=-6, drop=0, f_ua=-35, f_fa=110, b_ua=40, b_fa=140, prop='wind'),
        dict(f_th=34, f_sh=4, b_th=-26, b_sh=-4, lean=16, drop=1, f_ua=88, f_fa=90, b_ua=-20, b_fa=60, prop='hit'),
        dict(f_th=24, f_sh=0, b_th=-20, b_sh=0, lean=8, drop=0, f_ua=55, f_fa=120, b_ua=5, b_fa=130),
    ],
}
SPEED = {'idle': 3, 'walk': 8, 'crouch': 5, 'jump': 5, 'attack': 12}
LOOP = {'idle': True, 'walk': True, 'crouch': True, 'jump': True, 'attack': False}


# ---------------------------------------------------------------- luchadores
class Fighter:
    """Datos de un luchador. Los métodos hat/face/prop dibujan los accesorios."""
    id = ''
    nombre = ''
    stats = dict(speed=220, jump_force=-520, max_health=100)
    skin = rgb('e0a27a')
    hair = rgb('2b1d16')
    shirt = rgb('808080')
    sleeve = None                  # color de las mangas (por defecto, la remera)
    pants = rgb('3a3a48')
    shoes = rgb('231c1c')
    forearm_skin = False           # manga corta: antebrazo con piel
    # proporciones
    thigh, shin, torso, head, upper, fore = 11, 11, 17, 6, 9, 9
    shoulder_w, hip_w, belly = 11, 9, 0
    leg_w, arm_w = 5, 4
    skirt = None                   # color de pollera (tapa los muslos)
    glove = None                   # puños grandes de un color

    def torso_fill(self, x, y, top, bot):
        return self.shirt

    def hat(self, d, hc, r):
        # pelo corto
        d.pieslice([hc[0] - r, hc[1] - r - 1, hc[0] + r, hc[1] + r - 1], 180, 360, fill=self.hair)
        d.rectangle([hc[0] - r, hc[1] - 2, hc[0] - r + 2, hc[1] + 2], fill=self.hair)

    def face(self, d, hc, r):
        pass

    def prop(self, d, hand, ang, kind):
        pass


class Abuela(Fighter):
    id, nombre = 'abuela', 'La Abuela'
    stats = dict(speed=180, jump_force=-420, max_health=120)
    skin = rgb('e8b896'); hair = rgb('d8d8e0')
    shirt = rgb('7a4a9a'); sleeve = rgb('7a4a9a')       # saquito violeta
    skirt = rgb('3d5a8a'); pants = rgb('d9b89a'); shoes = rgb('3a2a2a')
    thigh, shin, torso, head = 9, 10, 15, 6
    shoulder_w, hip_w = 10, 11

    def torso_fill(self, x, y, top, bot):
        # saquito abierto con blusa floreada al medio
        if abs(x - self._mid(y, top, bot)) <= 1:
            return rgb('f2e6c8') if (x + y) % 3 else rgb('d0506a')
        return self.shirt

    def _mid(self, y, top, bot):
        return top[0] + (bot[0] - top[0]) * (y - top[1]) / max(1, bot[1] - top[1]) + 2

    def hat(self, d, hc, r):
        d.pieslice([hc[0] - r, hc[1] - r - 1, hc[0] + r, hc[1] + r - 1], 180, 360, fill=self.hair)
        d.ellipse([hc[0] - r - 3, hc[1] - r - 2, hc[0] - r + 3, hc[1] - r + 4], fill=self.hair)   # rodete
        d.rectangle([hc[0] - r, hc[1] - 2, hc[0] - r + 2, hc[1] + 3], fill=self.hair)

    def face(self, d, hc, r):
        # anteojos
        d.rectangle([hc[0] + 1, hc[1] - 2, hc[0] + 4, hc[1]], outline=rgb('202020'))
        d.point((hc[0] + 3, hc[1] - 1), fill=rgb('202020'))

    def prop(self, d, hand, ang, kind):
        # chancleta en la mano
        if kind:
            v = P(ang, 7)
            d.line([hand, add(hand, v)], fill=rgb('2e8a5a'), width=4)
            d.line([add(hand, P(ang, 2)), add(hand, P(ang, 5))], fill=rgb('f0d040'), width=1)


class Taxista(Fighter):
    id, nombre = 'taxista', 'El Tachero'
    stats = dict(speed=180, jump_force=-420, max_health=120)
    skin = rgb('d49a70'); hair = rgb('1e1612')
    shirt = rgb('f0c020'); sleeve = rgb('f0c020'); pants = rgb('2a2a30'); shoes = rgb('1a1414')
    forearm_skin = True
    torso, head = 17, 6
    shoulder_w, hip_w, belly = 13, 11, 3
    leg_w, arm_w = 6, 5

    def torso_fill(self, x, y, top, bot):
        # chaleco negro sobre camisa amarilla
        mid = top[0] + (bot[0] - top[0]) * (y - top[1]) / max(1, bot[1] - top[1])
        if x < mid + 1 or x > mid + 5:
            return rgb('2a2a2e')
        return self.shirt

    def hat(self, d, hc, r):
        d.pieslice([hc[0] - r, hc[1] - r - 2, hc[0] + r, hc[1] + r - 3], 180, 360, fill=rgb('1c1c22'))
        d.rectangle([hc[0] - r, hc[1] - 3, hc[0] + r + 4, hc[1] - 2], fill=rgb('1c1c22'))   # visera
        d.rectangle([hc[0] - 2, hc[1] - r, hc[0] + 2, hc[1] - r + 1], fill=self.shirt)    # "TAXI"

    def face(self, d, hc, r):
        d.rectangle([hc[0] + 2, hc[1] + 2, hc[0] + 6, hc[1] + 3], fill=self.hair)         # bigote


class Puma(Fighter):
    id, nombre = 'puma_porteno', 'El Puma Porteño'
    stats = dict(speed=260, jump_force=-560, max_health=95)
    skin = rgb('d8a27c'); hair = rgb('1a1410')
    shirt = rgb('1e1e24'); sleeve = rgb('1e1e24'); pants = rgb('34507a'); shoes = rgb('e8e8e8')
    forearm_skin = True
    shoulder_w, hip_w = 12, 9

    def hat(self, d, hc, r):
        # pelo corto peinado para arriba
        d.pieslice([hc[0] - r, hc[1] - r - 2, hc[0] + r, hc[1] + r - 2], 180, 360, fill=self.hair)
        d.rectangle([hc[0] - r, hc[1] - 3, hc[0] - r + 1, hc[1] + 1], fill=self.hair)


class Gaucho(Fighter):
    id, nombre = 'gaucho', 'El Gaucho'
    stats = dict(speed=230, jump_force=-520, max_health=105)
    skin = rgb('c88a60'); hair = rgb('2a1c14')
    shirt = rgb('b02a30'); sleeve = rgb('ece4d4'); pants = rgb('d8ccb0'); shoes = rgb('2a1a12')
    leg_w = 6

    def torso_fill(self, x, y, top, bot):
        # poncho rojo con guarda negra y pañuelo blanco
        if y <= top[1] + 1:
            return rgb('f4f0e8')
        if bot[1] - y in (2, 3):
            return rgb('20181a')
        return self.shirt

    def hat(self, d, hc, r):
        d.ellipse([hc[0] - r - 1, hc[1] - r - 2, hc[0] + r + 2, hc[1] - 1], fill=rgb('1c1c22'))   # boina
        d.rectangle([hc[0] - r, hc[1] - 2, hc[0] - r + 1, hc[1] + 1], fill=self.hair)

    def face(self, d, hc, r):
        d.rectangle([hc[0] + 2, hc[1] + 2, hc[0] + 6, hc[1] + 3], fill=self.hair)
        d.line([(hc[0] + 3, hc[1] + 4), (hc[0] + 3, hc[1] + 5)], fill=self.hair)

    def prop(self, d, hand, ang, kind):
        # rebenque
        if kind:
            tip = add(hand, P(ang + (25 if kind == 'wind' else -10), 14))
            d.line([hand, tip], fill=rgb('5a3820'), width=2)
            d.line([tip, add(tip, P(ang + 40, 4))], fill=rgb('8a6040'), width=1)


class Parrillero(Fighter):
    id, nombre = 'parrillero', 'El Parrillero'
    stats = dict(speed=190, jump_force=-440, max_health=130)
    skin = rgb('e0a07a'); hair = rgb('3a2a20')
    shirt = rgb('6ab0de'); sleeve = rgb('6ab0de'); pants = rgb('4a4038'); shoes = rgb('2a2020')
    forearm_skin = True
    shoulder_w, hip_w, belly = 13, 12, 4
    leg_w, arm_w = 6, 5

    def torso_fill(self, x, y, top, bot):
        # delantal blanco con manchas de grasa
        mid = top[0] + (bot[0] - top[0]) * (y - top[1]) / max(1, bot[1] - top[1])
        if x >= mid - 1 and y >= top[1] + 3:
            return rgb('b07040') if (x * 7 + y * 3) % 23 == 0 else rgb('f2f2ec')
        return self.shirt

    def hat(self, d, hc, r):
        # pelado con costados
        d.rectangle([hc[0] - r, hc[1] - 3, hc[0] - r + 2, hc[1] + 2], fill=self.hair)

    def face(self, d, hc, r):
        d.rectangle([hc[0] + 2, hc[1] + 2, hc[0] + 6, hc[1] + 3], fill=self.hair)

    def prop(self, d, hand, ang, kind):
        # chorizo
        if kind:
            tip = add(hand, P(ang - 20, 9))
            d.line([hand, tip], fill=rgb('8a2a1a'), width=3)
            d.point(tip, fill=rgb('f0e0d0'))


class Hincha(Fighter):
    id, nombre = 'hincha', 'El Hincha'
    stats = dict(speed=250, jump_force=-560, max_health=95)
    skin = rgb('d49a72'); hair = rgb('1e1612')
    shirt = rgb('2a8a4a'); pants = rgb('34507a'); shoes = rgb('f0f0f0')
    forearm_skin = True

    def torso_fill(self, x, y, top, bot):
        # camiseta a bastones
        return self.shirt if (x // 2) % 2 else rgb('f2f2ee')

    def hat(self, d, hc, r):
        # piluso
        d.pieslice([hc[0] - r, hc[1] - r - 2, hc[0] + r, hc[1] + r - 2], 180, 360, fill=rgb('f2f2ee'))
        d.rectangle([hc[0] - r - 2, hc[1] - 3, hc[0] + r + 2, hc[1] - 2], fill=rgb('f2f2ee'))

    def face(self, d, hc, r):
        d.rectangle([hc[0] + 4, hc[1] + 3, hc[0] + 5, hc[1] + 3], fill=rgb('6a2a2a'))   # boca gritando
        d.point((hc[0] + 4, hc[1] + 4), fill=rgb('6a2a2a'))


FIGHTERS = [Abuela(), Taxista(), Puma(), Gaucho(), Parrillero(), Hincha()]


# ---------------------------------------------------------------- dibujo
def draw_frame(f: Fighter, pose: dict) -> Image.Image:
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    shoe_h = 2

    # altura de la cadera: el pie más bajo toca el piso
    def foot_dy(th, sh):
        return P(th, f.thigh)[1] + P(sh, f.shin)[1]
    low = max(foot_dy(pose['f_th'], pose['f_sh']), foot_dy(pose['b_th'], pose['b_sh']))
    hy = GROUND - shoe_h - low - pose.get('lift', 0) + (0 if pose.get('lift') else 0)
    hip = (CX, hy)

    def leg(th, sh, dx, dark):
        top = (hip[0] + dx, hip[1])
        knee = add(top, P(th, f.thigh))
        foot = add(knee, P(sh, f.shin))
        c = shade(f.pants, 0.72) if dark else f.pants
        d.line([top, knee], fill=c, width=f.leg_w)
        d.line([knee, foot], fill=c, width=f.leg_w - 1)
        d.ellipse([knee[0] - f.leg_w / 2 + 0.5, knee[1] - f.leg_w / 2 + 0.5, knee[0] + f.leg_w / 2 - 0.5, knee[1] + f.leg_w / 2 - 0.5], fill=c)
        s = shade(f.shoes, 0.75) if dark else f.shoes
        d.rectangle([foot[0] - 2, foot[1] - 1, foot[0] + 3, foot[1] + shoe_h - 1], fill=s)

    lean = pose['lean']
    sc = add(hip, (math.sin(math.radians(lean)) * f.torso, -math.cos(math.radians(lean)) * f.torso))

    def arm(ua, fa, dark, front):
        sh = add(sc, (2 if front else -2, 2))
        elbow = add(sh, P(ua, f.upper))
        hand = add(elbow, P(fa, f.fore))
        sl = f.sleeve or f.shirt
        sk = f.skin
        if dark:
            sl, sk = shade(sl, 0.72), shade(sk, 0.8)
        d.line([sh, elbow], fill=sl, width=f.arm_w)
        d.line([elbow, hand], fill=sk if f.forearm_skin else sl, width=f.arm_w - 1)
        g = f.glove or sk
        if dark and f.glove:
            g = shade(g, 0.75)
        r = 2 if not f.glove else 3
        d.ellipse([hand[0] - r, hand[1] - r, hand[0] + r, hand[1] + r], fill=g)
        return hand, fa

    # brazo y pierna de atrás
    arm(pose['b_ua'], pose['b_fa'], True, False)
    leg(pose['b_th'], pose['b_sh'], -1, True)

    # torso (se pinta píxel por píxel para permitir rayas, chalecos, etc.)
    sw, hw = f.shoulder_w, f.hip_w
    top_l, top_r = (sc[0] - sw / 2, sc[1]), (sc[0] + sw / 2, sc[1])
    bot_l, bot_r = (hip[0] - hw / 2, hip[1] + 1), (hip[0] + hw / 2, hip[1] + 1)
    poly = [top_l, top_r]
    if f.belly:
        poly.append(((top_r[0] + bot_r[0]) / 2 + f.belly, (top_r[1] + bot_r[1]) / 2 + 2))
    poly += [bot_r, bot_l]
    mask = Image.new('L', (W, H), 0)
    ImageDraw.Draw(mask).polygon(poly, fill=255)
    px = img.load()
    mp = mask.load()
    for y in range(H):
        for x in range(W):
            if mp[x, y]:
                px[x, y] = f.torso_fill(x, y, top_l, bot_l)
    # pollera
    if f.skirt:
        kf = add((hip[0] + 1, hip[1]), P(pose['f_th'], f.thigh))
        kb = add((hip[0] - 1, hip[1]), P(pose['b_th'], f.thigh))
        d.polygon([bot_l, bot_r, (max(kf[0], kb[0]) + 3, max(kf[1], kb[1]) + 1), (min(kf[0], kb[0]) - 3, max(kf[1], kb[1]) + 1)], fill=f.skirt)

    leg(pose['f_th'], pose['f_sh'], 1, False)
    if f.skirt:   # la pollera tapa el muslo de adelante también
        kf = add((hip[0] + 1, hip[1]), P(pose['f_th'], f.thigh))
        kb = add((hip[0] - 1, hip[1]), P(pose['b_th'], f.thigh))
        d.polygon([bot_l, bot_r, (max(kf[0], kb[0]) + 3, max(kf[1], kb[1]) + 1), (min(kf[0], kb[0]) - 3, max(kf[1], kb[1]) + 1)], fill=f.skirt)
        d.line([(min(kf[0], kb[0]) - 3, max(kf[1], kb[1]) + 1), (max(kf[0], kb[0]) + 3, max(kf[1], kb[1]) + 1)], fill=shade(f.skirt, 0.7))

    # cabeza
    r = f.head
    hc = add(sc, (1 + math.sin(math.radians(lean)) * 3, -2 - r))
    d.rectangle([sc[0] - 1, sc[1] - 3, sc[0] + 2, sc[1]], fill=f.skin)              # cuello
    d.ellipse([hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r], fill=f.skin)
    d.rectangle([hc[0] + r - 1, hc[1], hc[0] + r, hc[1] + 1], fill=shade(f.skin, 0.9))   # nariz
    d.point((hc[0] + r - 1, hc[1] + 1), fill=shade(f.skin, 0.75))
    d.point((hc[0] - 1, hc[1]), fill=shade(f.skin, 0.8))                              # oreja
    f.hat(d, hc, r)
    d.rectangle([hc[0] + 2, hc[1] - 1, hc[0] + 3, hc[1] - 1], fill=OUTLINE)          # ojo
    f.face(d, hc, r)

    # brazo de adelante y objeto
    hand, fa = arm(pose['f_ua'], pose['f_fa'], False, True)
    f.prop(d, hand, fa, pose.get('prop'))

    return outline(img)


def outline(img: Image.Image) -> Image.Image:
    """Contorno de 1 px alrededor de la silueta."""
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(H):
        for x in range(W):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and src[nx, ny][3]:
                    dst[x, y] = OUTLINE
                    break
    # sin semitransparencias: todo opaco o vacío
    for y in range(H):
        for x in range(W):
            c = dst[x, y]
            dst[x, y] = c[:3] + (255,) if c[3] >= 128 else (0, 0, 0, 0)
    return out


SCALE = 4
BASE_SCRIPT_UID = 'uid://oblh4hmuf6vy'


def escena(f: Fighter, frame_h: int = H, ground: int = GROUND, scale: float = SCALE, filtro: int = 1) -> str:
    """Escena de Godot del luchador: CharacterBody2D + AnimatedSprite2D + colisiones de pie y agachado.
    frame_h/ground: alto del cuadro y fila del piso; scale: aumento en pantalla; filtro: 1 = pixelado, 2 = suavizado."""
    path = os.path.join(ROOT, 'scenes', 'fighters', f.id, f'{f.id}.tscn')
    uid = ''
    if os.path.exists(path):   # conservar el uid para no romper referencias
        head = open(path, encoding='utf-8').readline()
        if 'uid="' in head:
            uid = head.split('uid="')[1].split('"')[0]
    ext, n = [f'[ext_resource type="Script" uid="{BASE_SCRIPT_UID}" path="res://scenes/fighters/base/base_fighter.gd" id="1_base"]'], 1
    anims = []
    for anim, poses in POSES.items():
        fr = []
        for i in range(1, len(poses) + 1):
            n += 1
            rid = f'{n}_{anim}{i}'
            ext.append(f'[ext_resource type="Texture2D" path="res://assets/sprites/fighters/{f.id}/{anim}/{i}.png" id="{rid}"]')
            fr.append('{\n"duration": 1.0,\n"texture": ExtResource("%s")\n}' % rid)
        anims.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}' % (', '.join(fr), 'true' if LOOP[anim] else 'false', anim, SPEED[anim]))
    feet = ground - frame_h // 2    # y del piso dentro del cuadro, medido desde el centro
    s = f.stats
    return '\n'.join([
        '[gd_scene format=3 uid="%s"]' % uid if uid else '[gd_scene format=3]', '',
        *ext, '',
        '[sub_resource type="SpriteFrames" id="SpriteFrames_1"]',
        'animations = [' + ', '.join(anims) + ']', '',
        '[sub_resource type="RectangleShape2D" id="Shape_standard"]', 'size = Vector2(56, 216)', '',
        '[sub_resource type="RectangleShape2D" id="Shape_crouch"]', 'size = Vector2(72, 152)', '',
        f'[node name="{f.id}" type="CharacterBody2D"]',
        'script = ExtResource("1_base")',
        f'fighter_name = "{f.nombre}"',
        f'speed = {s["speed"]}', f'jump_force = {s["jump_force"]}', f'max_health = {s["max_health"]}', '',
        '[node name="AnimatedSprite2D" type="AnimatedSprite2D" parent="."]',
        f'texture_filter = {filtro}',
        f'scale = Vector2({scale:g}, {scale:g})',
        'sprite_frames = SubResource("SpriteFrames_1")',
        'animation = &"idle"',
        f'offset = Vector2(0, -{feet})', '',
        '[node name="collision_standard" type="CollisionShape2D" parent="."]',
        'position = Vector2(0, -108)', 'shape = SubResource("Shape_standard")', '',
        '[node name="collision_crouch" type="CollisionShape2D" parent="."]',
        'position = Vector2(0, -76)', 'shape = SubResource("Shape_crouch")', 'disabled = true', '',
    ])


def main():
    if '--escenas' in sys.argv:
        for f in FIGHTERS:
            p = os.path.join(ROOT, 'scenes', 'fighters', f.id, f'{f.id}.tscn')
            os.makedirs(os.path.dirname(p), exist_ok=True)
            txt = escena(f)   # primero leer el uid viejo, después pisar el archivo
            open(p, 'w', encoding='utf-8').write(txt)
        print('escenas:', ', '.join(f.id for f in FIGHTERS))
    hoja = '--hoja' in sys.argv
    frames = {}
    for f in FIGHTERS:
        for anim, poses in POSES.items():
            folder = os.path.join(OUT, f.id, anim)
            os.makedirs(folder, exist_ok=True)
            for i, p in enumerate(poses, 1):
                im = draw_frame(f, p)
                im.save(os.path.join(folder, f'{i}.png'))
                frames.setdefault(f.id, []).append(im)
    print(f'{len(FIGHTERS)} luchadores, {sum(len(v) for v in POSES.values())} cuadros cada uno → {OUT}')
    if hoja:
        cols = max(len(v) for v in frames.values())
        z = 4
        sheet = Image.new('RGBA', (cols * W * z, len(frames) * H * z), (92, 110, 130, 255))
        for r, (k, ims) in enumerate(frames.items()):
            for c, im in enumerate(ims):
                sheet.paste(im.resize((W * z, H * z), Image.NEAREST), (c * W * z, r * H * z), im.resize((W * z, H * z), Image.NEAREST))
        path = os.path.join(ROOT, 'tools', 'hoja_sprites.png')
        sheet.save(path)
        print('hoja:', path)


if __name__ == '__main__':
    main()
