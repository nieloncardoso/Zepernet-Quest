"""Gera os sons e as músicas do Zepernet Quest (WAV 16-bit mono).

Nada é baixado: todos os arquivos são sintetizados aqui. Rode com

    python tools/gen_audio.py

a partir da pasta do projeto. Os WAV vão para `audio/`.
"""

import math
import os
import random
import struct
import wave

SR = 22050
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "audio")

random.seed(7)


# ---------------------------------------------------------------- utilidades

def midi(n):
    return 440.0 * (2.0 ** ((n - 69) / 12.0))


class Track:
    def __init__(self, seconds):
        self.samples = [0.0] * int(seconds * SR)

    def add(self, start_seconds, samples, gain=1.0):
        i0 = int(start_seconds * SR)
        end = min(len(self.samples), i0 + len(samples))
        for i in range(max(0, i0), end):
            self.samples[i] += samples[i - i0] * gain

    def save(self, name, peak=0.9):
        data = bytearray()
        for x in self.samples:
            v = int(max(-1.0, min(1.0, x)) * 32767)
            data += struct.pack("<h", v)
        write_wav(name, data)


def write_wav(name, data):
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(bytes(data))
    print(f"{name:24s} {len(data) / 1024:8.1f} KB")


def tone(freq, dur, shape="square", duty=0.5, attack=0.006, release=0.06,
         gain=0.2, vibrato=0.0, slide=0.0, decay=0.0):
    n = max(1, int(dur * SR))
    out = []
    phase = 0.0
    a = max(1, int(attack * SR))
    r = max(1, int(release * SR))
    for i in range(n):
        t = i / SR
        f = freq + slide * (i / n)
        if vibrato:
            f *= 1.0 + vibrato * math.sin(2.0 * math.pi * 5.5 * t)
        phase += f / SR
        ph = phase % 1.0
        if shape == "square":
            v = 1.0 if ph < duty else -1.0
        elif shape == "tri":
            v = 4.0 * abs(ph - 0.5) - 1.0
        elif shape == "saw":
            v = 2.0 * ph - 1.0
        else:
            v = math.sin(2.0 * math.pi * ph)
        env = 1.0
        if i < a:
            env = i / a
        if i > n - r:
            env = min(env, (n - i) / r)
        if decay:
            env *= math.exp(-decay * t)
        out.append(v * env * gain)
    return out


def noise(dur, gain=0.2, decay=20.0, lowpass=0.0):
    n = max(1, int(dur * SR))
    out = []
    last = 0.0
    for i in range(n):
        t = i / SR
        raw = random.uniform(-1.0, 1.0)
        last = last * lowpass + raw * (1.0 - lowpass)
        out.append(last * math.exp(-decay * t) * gain)
    return out


def kick(dur=0.22, gain=0.45):
    n = max(1, int(dur * SR))
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = 105.0 * math.exp(-18.0 * t) + 42.0
        phase += f / SR
        env = math.exp(-9.0 * t)
        out.append(math.sin(2.0 * math.pi * phase) * env * gain)
    return out


def note(track, beat, beats, n, shape="square", duty=0.5, gain=0.15,
         bpm=112.0, **kw):
    dur = beats * 60.0 / bpm
    track.add(beat * 60.0 / bpm, tone(midi(n), dur, shape, duty, gain=gain, **kw))


# ---------------------------------------------------------------- efeitos

def make_sfx():
    # Pulo: subida curta e seca.
    t = Track(0.20)
    t.add(0.0, tone(300, 0.16, "square", duty=0.4, gain=0.22, slide=420.0,
                    release=0.08, decay=12.0))
    t.save("jump.wav")

    # Moeda: duas notas brilhantes.
    t = Track(0.34)
    t.add(0.0, tone(midi(88), 0.09, "square", duty=0.3, gain=0.20, decay=18.0))
    t.add(0.085, tone(midi(95), 0.22, "square", duty=0.3, gain=0.20, decay=9.0))
    t.add(0.085, tone(midi(83), 0.20, "sine", gain=0.06, decay=9.0))
    t.save("coin.wav")

    # Pisão no chefe e acerto na armadura.
    t = Track(0.36)
    t.add(0.0, kick(0.30, 0.55))
    t.add(0.0, noise(0.16, 0.24, 28.0, 0.35))
    t.add(0.0, tone(160, 0.20, "square", gain=0.14, slide=-90.0, decay=16.0))
    t.save("stomp.wav")

    t = Track(0.45)
    t.add(0.0, kick(0.38, 0.55))
    t.add(0.0, noise(0.30, 0.26, 12.0, 0.2))
    t.add(0.0, tone(120, 0.33, "saw", gain=0.18, slide=-70.0, decay=7.0,
                    duty=0.5))
    t.save("boss_hit.wav")

    # Dano no herói: descida áspera.
    t = Track(0.42)
    t.add(0.0, tone(420, 0.34, "square", duty=0.35, gain=0.20, slide=-270.0,
                    vibrato=0.02, decay=5.0))
    t.add(0.0, noise(0.12, 0.10, 24.0, 0.5))
    t.save("hurt.wav")

    # Game over: três notas graves descendo.
    t = Track(1.30)
    for i, n in enumerate([57, 53, 45]):
        t.add(i * 0.28, tone(midi(n), 0.55, "triangle", gain=0.22,
                             release=0.25, decay=2.4))
        t.add(i * 0.28, tone(midi(n - 12), 0.55, "sine", gain=0.10,
                             release=0.25, decay=2.4))
    t.save("gameover.wav")

    # Porta destrancando: arpejo de sino.
    t = Track(0.95)
    for i, n in enumerate([69, 73, 76, 81]):
        t.add(i * 0.09, tone(midi(n), 0.55, "sine", gain=0.16, decay=5.0,
                             release=0.2))
        t.add(i * 0.09, tone(midi(n + 12), 0.40, "square", duty=0.25,
                             gain=0.05, decay=8.0, release=0.15))
    t.save("door.wav")

    # Fanfarra de vitória.
    t = Track(2.60)
    for i, n in enumerate([62, 66, 69, 74]):
        t.add(i * 0.14, tone(midi(n), 0.30, "square", duty=0.32, gain=0.14,
                             decay=5.0))
        t.add(i * 0.14, tone(midi(n - 12), 0.30, "triangle", gain=0.10,
                             decay=5.0))
    for n in [74, 78, 81]:
        t.add(0.62, tone(midi(n), 1.7, "square", duty=0.3, gain=0.09,
                         release=0.5, decay=1.1))
    t.add(0.62, tone(midi(50), 1.8, "triangle", gain=0.16, release=0.5,
                     decay=0.8))
    t.add(0.62, noise(0.5, 0.12, 6.0, 0.4))
    t.save("victory.wav")

    # Bola de fogo: whoosh + estalo.
    t = Track(0.40)
    t.add(0.0, noise(0.32, 0.18, 9.0, 0.25))
    t.add(0.0, tone(600, 0.28, "saw", gain=0.10, slide=-430.0, decay=8.0))
    t.save("fireball.wav")

    # Rugido do chefe quando muda de fase.
    t = Track(1.10)
    t.add(0.0, tone(72, 0.95, "saw", gain=0.20, vibrato=0.09, decay=2.2,
                    release=0.3))
    t.add(0.0, tone(48, 0.95, "square", duty=0.4, gain=0.12, vibrato=0.06,
                    decay=2.0, release=0.3))
    t.add(0.0, noise(0.7, 0.16, 3.0, 0.15))
    t.save("roar.wav")

    # Impacto no chão do salto do chefe.
    t = Track(0.55)
    t.add(0.0, kick(0.45, 0.55))
    t.add(0.0, noise(0.42, 0.22, 7.0, 0.3))
    t.add(0.0, tone(90, 0.40, "saw", gain=0.12, slide=-45.0, decay=6.0))
    t.save("slam.wav")


# ---------------------------------------------------------------- músicas

STAGE_MELODY = [
    # (tempo em batidas, duração, nota MIDI)
    (0.0, 0.75, 74), (0.75, 0.25, 77), (1.0, 0.5, 76), (1.5, 0.5, 74),
    (2.0, 1.0, 69), (3.0, 1.0, 65),
    (4.0, 0.5, 76), (4.5, 0.5, 77), (5.0, 0.5, 79), (5.5, 0.5, 81),
    (6.0, 1.5, 77),
    (8.0, 0.75, 70), (8.75, 0.25, 74), (9.0, 0.5, 72), (9.5, 0.5, 70),
    (10.0, 1.0, 65), (11.0, 1.0, 62),
    (12.0, 0.5, 72), (12.5, 0.5, 74), (13.0, 0.5, 76), (13.5, 0.5, 77),
    (14.0, 1.5, 74),
    (16.0, 0.75, 77), (16.75, 0.25, 81), (17.0, 0.5, 79), (17.5, 0.5, 77),
    (18.0, 1.0, 72), (19.0, 1.0, 69),
    (20.0, 0.5, 79), (20.5, 0.5, 77), (21.0, 0.5, 76), (21.5, 0.5, 74),
    (22.0, 1.5, 76),
    (24.0, 0.75, 76), (24.75, 0.25, 79), (25.0, 0.5, 77), (25.5, 0.5, 76),
    (26.0, 1.0, 79), (27.0, 1.0, 72),
    (28.0, 0.5, 74), (28.5, 0.5, 76), (29.0, 0.5, 77), (29.5, 0.5, 79),
    (30.0, 2.0, 81),
]

STAGE_CHORDS = [
    [62, 65, 69], [62, 65, 69], [58, 62, 65], [58, 62, 65],
    [65, 69, 72], [65, 69, 72], [60, 64, 67], [60, 64, 67],
]
STAGE_ROOTS = [50, 50, 46, 46, 53, 53, 48, 48]

BOSS_CHORDS = [
    [50, 53, 57], [50, 53, 57], [46, 50, 53], [46, 50, 53],
    [43, 46, 50], [43, 46, 50], [45, 49, 52], [45, 49, 52],
]
BOSS_ROOTS = [38, 38, 34, 34, 31, 31, 33, 33]
BOSS_MELODY = [
    (0.0, 0.5, 62), (0.5, 0.5, 62), (1.0, 0.5, 65), (1.5, 0.5, 64),
    (2.0, 0.5, 62), (2.5, 0.5, 57), (3.0, 0.5, 62), (3.5, 0.5, 60),
    (4.0, 0.5, 62), (4.5, 0.5, 65), (5.0, 1.0, 68), (6.0, 0.5, 67),
    (6.5, 0.5, 65), (7.0, 1.0, 64),
    (8.0, 0.5, 58), (8.5, 0.5, 62), (9.0, 0.5, 65), (9.5, 0.5, 62),
    (10.0, 1.0, 58), (11.0, 1.0, 56),
    (12.0, 0.5, 55), (12.5, 0.5, 58), (13.0, 0.5, 62), (13.5, 0.5, 65),
    (14.0, 1.0, 62), (15.0, 1.0, 58),
    (16.0, 0.5, 55), (16.5, 0.5, 58), (17.0, 0.5, 62), (17.5, 0.5, 67),
    (18.0, 0.5, 65), (18.5, 0.5, 62), (19.0, 1.0, 58),
    (20.0, 0.5, 57), (20.5, 0.5, 60), (21.0, 0.5, 64), (21.5, 0.5, 67),
    (22.0, 0.5, 65), (22.5, 0.5, 64), (23.0, 1.0, 62),
    (24.0, 0.5, 57), (24.5, 0.5, 61), (25.0, 0.5, 64), (25.5, 0.5, 69),
    (26.0, 0.5, 67), (26.5, 0.5, 64), (27.0, 1.0, 61),
    (28.0, 0.5, 62), (28.5, 0.5, 64), (29.0, 0.5, 65), (29.5, 0.5, 67),
    (30.0, 2.0, 69),
]


def make_stage():
    bpm = 112.0
    beat = 60.0 / bpm
    bars = 8
    total = bars * 4 * beat + 0.05
    t = Track(total)

    # Melodia principal.
    for start, dur, n in STAGE_MELODY:
        t.add(start * beat, tone(midi(n), dur * beat, "square", duty=0.28,
                                 gain=0.11, vibrato=0.006, release=0.05))

    # Baixo e arpejo.
    for bar in range(bars):
        root = STAGE_ROOTS[bar]
        chord = STAGE_CHORDS[bar]
        base = bar * 4 * beat
        t.add(base, tone(midi(root), 1.7 * beat, "triangle", gain=0.19,
                         release=0.10))
        t.add(base + 2.0 * beat, tone(midi(root), 1.7 * beat, "triangle",
                                      gain=0.16, release=0.10))
        t.add(base + 1.0 * beat, tone(midi(root + 7), 0.7 * beat, "triangle",
                                      gain=0.11, release=0.06))
        t.add(base + 3.0 * beat, tone(midi(root + 7), 0.7 * beat, "triangle",
                                      gain=0.11, release=0.06))
        pattern = [0, 1, 2, 1, 0, 1, 2, 1]
        for i, idx in enumerate(pattern):
            t.add(base + i * 0.5 * beat,
                  tone(midi(chord[idx] + 12), 0.42 * beat, "tri",
                       gain=0.035, decay=9.0, release=0.05))

    # Bateria leve.
    for bar in range(bars):
        base = bar * 4 * beat
        for b in (0.0, 2.0):
            t.add(base + b * beat, kick(0.20, 0.32))
        for b in (1.0, 3.0):
            t.add(base + b * beat, noise(0.13, 0.09, 22.0, 0.35))
        for i in range(8):
            t.add(base + i * 0.5 * beat,
                  noise(0.05, 0.028 if i % 2 else 0.040, 55.0, 0.75))

    t.save("music_stage.wav")


def make_boss():
    bpm = 150.0
    beat = 60.0 / bpm
    bars = 8
    total = bars * 4 * beat + 0.05
    t = Track(total)

    # Drone grave.
    t.add(0.0, tone(midi(26), total - 0.05, "saw", gain=0.045,
                    release=0.4, vibrato=0.002))

    for start, dur, n in BOSS_MELODY:
        t.add(start * beat, tone(midi(n), dur * beat, "square", duty=0.32,
                                 gain=0.115, vibrato=0.004, release=0.05))
        t.add(start * beat, tone(midi(n - 12), dur * beat, "tri",
                                 gain=0.07, release=0.05))

    for bar in range(bars):
        root = BOSS_ROOTS[bar]
        chord = BOSS_CHORDS[bar]
        base = bar * 4 * beat
        for i in range(8):
            n = root + (12 if i % 4 == 3 else 0)
            t.add(base + i * 0.5 * beat,
                  tone(midi(n), 0.34 * beat, "square", duty=0.5,
                       gain=0.075, release=0.03))
        # Acorde sombrio sustentado.
        for idx, n in enumerate(chord):
            t.add(base, tone(midi(n + 12), 3.8 * beat, "saw",
                             gain=0.018, release=0.3, vibrato=0.003))

    for bar in range(bars):
        base = bar * 4 * beat
        for b in (0.0, 1.5, 2.5):
            t.add(base + b * beat, kick(0.20, 0.38))
        for b in (1.0, 3.0):
            t.add(base + b * beat, noise(0.14, 0.11, 18.0, 0.3))
        for i in range(8):
            t.add(base + i * 0.5 * beat,
                  noise(0.045, 0.022, 60.0, 0.8))
        if bar % 4 == 0:
            t.add(base, noise(0.8, 0.09, 3.0, 0.6))

    t.save("music_boss.wav")


def make_victory_music():
    bpm = 126.0
    beat = 60.0 / bpm
    t = Track(6.2)

    chords = [[50, 54, 57], [55, 59, 62], [57, 61, 64], [50, 54, 57]]
    for bar, chord in enumerate(chords):
        base = bar * 4 * beat
        for n in chord:
            t.add(base, tone(midi(n), 3.6 * beat, "triangle", gain=0.07,
                             release=0.25))
        t.add(base, tone(midi(chord[0] - 12), 1.7 * beat, "triangle",
                         gain=0.13, release=0.1))

    melody = [
        (0.0, 0.5, 74), (0.5, 0.5, 78), (1.0, 0.5, 81), (1.5, 0.5, 78),
        (2.0, 1.0, 74), (3.0, 0.5, 81), (3.5, 0.5, 86),
        (4.0, 1.5, 85), (5.5, 0.5, 81), (6.0, 1.0, 78), (7.0, 1.0, 74),
        (8.0, 0.5, 76), (8.5, 0.5, 78), (9.0, 0.5, 81), (9.5, 0.5, 83),
        (10.0, 2.0, 86),
        (12.0, 3.5, 86),
    ]
    for start, dur, n in melody:
        t.add(start * beat, tone(midi(n), dur * beat, "square", duty=0.3,
                                 gain=0.10, vibrato=0.004, release=0.12))

    for b in range(0, 16, 2):
        t.add(b * beat, kick(0.22, 0.30))
    t.add(0.0, noise(0.9, 0.08, 3.0, 0.5))
    t.save("music_victory.wav")


def main():
    os.makedirs(OUT, exist_ok=True)
    make_sfx()
    make_stage()
    make_boss()
    make_victory_music()
    print("audio pronto em", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
