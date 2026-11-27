"""Gera os efeitos sonoros do jogo por síntese (sem amostras de terceiros).
Uso, na raiz do projeto:  python tools/make_sounds.py
Saída: assets/audio/*.wav (44,1 kHz, mono, 16 bits). Rode a importação do Godot depois.
"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(seconds):
    return rng.uniform(-1.0, 1.0, int(RATE * seconds))


def smooth(signal, width):
    """Passa-baixa simples: média móvel de `width` amostras."""
    if width <= 1:
        return signal
    return np.convolve(signal, np.ones(width) / width, mode="same")


def decay(seconds, rate):
    return np.exp(-t(seconds) * rate)


def sweep(seconds, start, end, shape="sine"):
    x = t(seconds)
    freq = start * (end / start) ** (x / seconds)
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    if shape == "square":
        return np.sign(np.sin(phase))
    if shape == "saw":
        return 2.0 * ((phase / (2 * np.pi)) % 1.0) - 1.0
    return np.sin(phase)


def mix(*parts):
    length = max(len(p) for p in parts)
    out = np.zeros(length)
    for p in parts:
        out[: len(p)] += p
    return out


def crush(signal, steps, hold):
    """Som de dado corrompido: poucos níveis de volume e amostras repetidas."""
    held = np.repeat(signal[::hold], hold)[: len(signal)]
    return np.round(held * steps) / steps


def fade(signal, seconds=0.004):
    n = min(int(RATE * seconds), len(signal) // 2)
    signal = signal.copy()
    signal[:n] *= np.linspace(0, 1, n)
    signal[-n:] *= np.linspace(1, 0, n)
    return signal


def save(name, signal, gain=0.8):
    signal = fade(signal)
    peak = np.max(np.abs(signal)) or 1.0
    data = (signal / peak * gain * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())


def whoosh(seconds, width, bright=1.0):
    x = t(seconds)
    env = np.sin(np.pi * x / seconds) ** 2
    body = smooth(noise(seconds), width)
    return (body + bright * 0.25 * (noise(seconds) - smooth(noise(seconds), 6))) * env


os.makedirs(OUT, exist_ok=True)

# Estalo de dedos: clique seco e um "ping" curto.
save("snap", mix(noise(0.006) * decay(0.006, 500), 0.7 * sweep(0.07, 2600, 2200) * decay(0.07, 60),
                 0.35 * smooth(noise(0.05), 3) * decay(0.05, 90)))
# Chute cortando o ar, e o mesmo mais pesado.
save("whoosh", whoosh(0.2, 14), 0.55)
save("whoosh_heavy", whoosh(0.3, 26), 0.65)
save("dash", whoosh(0.16, 12, 0.6), 0.45)
# Esquiva: um sopro curto e abafado de tecido, quase imperceptível.
save("dodge", whoosh(0.1, 30, 0.0), 0.28)
# Impactos: batida grave com um estalo por cima.
save("hit", mix(sweep(0.13, 150, 60) * decay(0.13, 28), 0.6 * smooth(noise(0.03), 2) * decay(0.03, 160)))
save("hit_heavy", mix(sweep(0.24, 120, 38) * decay(0.24, 15), 0.7 * smooth(noise(0.05), 3) * decay(0.05, 90),
                      0.3 * sweep(0.1, 900, 300, "saw") * decay(0.1, 40)), 0.9)
# Troca de dimensão: falha digital, descendo e subindo.
glitch = np.concatenate([sweep(0.07, 1400, 300, "square"), sweep(0.05, 220, 1800, "square"),
                         sweep(0.09, 2400, 500, "square")])
save("shift", mix(crush(glitch, 6, 9) * decay(0.21, 6), 0.4 * crush(noise(0.21), 4, 30) * decay(0.21, 14)), 0.5)
# Pausa: vidro. Soltar o tempo: o mesmo som ao contrário.
glass = sum(np.sin(2 * np.pi * f * t(0.5)) * decay(0.5, d) for f, d in ((2100, 9), (3170, 12), (4730, 16), (6350, 22)))
freeze = mix(glass, 0.3 * smooth(noise(0.04), 2) * decay(0.04, 120))
save("freeze", freeze, 0.55)
save("resume", freeze[::-1], 0.5)
# Pegar um objeto: dois toques subindo.
save("pickup", np.concatenate([sweep(0.05, 700, 760) * decay(0.05, 30), sweep(0.08, 1050, 1150) * decay(0.08, 25)]), 0.5)
# Formas do objeto transformado.
save("beam", mix(sweep(0.34, 1100, 180, "saw") * decay(0.34, 7), 0.4 * smooth(noise(0.34), 4) * decay(0.34, 9)), 0.6)
save("blade", mix(whoosh(0.18, 5, 2.2), 0.4 * sweep(0.16, 3200, 900) * decay(0.16, 18)), 0.6)
save("burst", mix(smooth(noise(0.5), 40) * decay(0.5, 7), sweep(0.4, 90, 30) * decay(0.4, 8)), 0.95)
save("shrink", sweep(0.26, 1500, 240, "square") * decay(0.26, 9) * 0.6 + 0.4 * sweep(0.26, 3000, 480) * decay(0.26, 9), 0.45)
# Transformação: acorde que sobe.
x = t(0.7)
rise = sum(sweep(0.7, f, f * 2.0) for f in (196, 247, 294, 392)) * (x / 0.7) ** 1.5
save("transform", mix(rise, 0.5 * smooth(noise(0.7), 10) * (x / 0.7) ** 3), 0.7)
# Inimigo apagado: ruído corrompido que cai de tom.
save("dissolve", crush(sweep(0.3, 1800, 150, "square") * 0.5 + noise(0.3) * 0.5, 4, 22) * decay(0.3, 8), 0.45)
# Pulo e pouso.
save("jump", sweep(0.09, 260, 520) * decay(0.09, 22), 0.3)
save("land", mix(sweep(0.09, 110, 50) * decay(0.09, 35), 0.3 * smooth(noise(0.04), 5) * decay(0.04, 80)), 0.5)
print("sons gerados em", os.path.normpath(OUT), ":", ", ".join(sorted(os.listdir(OUT))))
