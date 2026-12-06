"""Gera o som ambiente da praça (tarefa 052) por síntese própria, sem amostras de terceiros.

Uso, na raiz do projeto:
    python tools/make_ambience.py                        # gera assets/audio/ambience/*.wav
    python tools/make_ambience.py --spectrograms PASTA   # e espectrogramas PNG (precisa do Pillow)
Saída: 44,1 kHz, mono, 16 bits, pico em -1,5 dBFS, semente fixa (rodar de novo gera os mesmos
arquivos). Os laços emendam sem clique (o fim faz crossfade com o começo) e levam um bloco
`smpl` com o laço inteiro; o PlazaAmbience também liga o laço por código.
Rode a importação do Godot depois:  godot_console --headless --path . --import --quit

Não importa tools/make_sounds.py: aquele script gera os sons do herói ao ser importado. As
funções básicas seguem o mesmo estilo (numpy puro, sem scipy).
"""
import os
import struct
import sys
import zlib

import numpy as np

RATE = 44100
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "ambience"))
SEED = 52
PEAK_DB = -1.5
LOOP_PROBE = 0.05  # o teste compara o RMS destes segundos no começo e no fim do laço


# --- utilidades ----------------------------------------------------------------------

def samples(seconds):
    return int(round(seconds * RATE))


def times(count):
    return np.arange(count) / RATE


def db(value):
    return 10.0 ** (value / 20.0)


def rng_for(name):
    """Um gerador por som: mudar um som não muda os outros."""
    return np.random.default_rng([SEED, zlib.crc32(name.encode("utf-8"))])


def rms(signal):
    return float(np.sqrt(np.mean(np.square(signal)))) + 1e-12


def boxcar(signal, width):
    """Média móvel de `width` amostras ao longo do eixo 0, sem atraso (bordas repetidas)."""
    if width <= 1:
        return signal
    left = width // 2
    right = width - 1 - left
    padded = np.concatenate([np.repeat(signal[:1], left, axis=0), signal, np.repeat(signal[-1:], right, axis=0)], axis=0)
    total = np.cumsum(padded, axis=0)
    total = np.concatenate([np.zeros_like(total[:1]), total], axis=0)
    return (total[width:] - total[:-width]) / width


def soften(signal, width):
    """Duas médias móveis seguidas (janela triangular de ~`width` amostras)."""
    half = max(1, width // 2 + 1)
    return boxcar(boxcar(signal, half), half)


def smooth_noise(rng, count, seconds):
    """Ruído lento, entre -1 e 1 mais ou menos (para deriva e oscilações)."""
    raw = soften(rng.standard_normal(count), samples(seconds))
    return raw / (np.max(np.abs(raw)) + 1e-12)


def fade(signal, seconds=0.004):
    n = min(samples(seconds), len(signal) // 2)
    signal = signal.copy()
    signal[:n] *= np.linspace(0.0, 1.0, n)
    signal[-n:] *= np.linspace(1.0, 0.0, n)
    return signal


def delayed(signal, seconds, length=None):
    length = len(signal) if length is None else length
    out = np.zeros(length)
    d = samples(seconds)
    if d < length:
        part = signal[: length - d]
        out[d : d + len(part)] += part
    return out


def place(out, sound, start):
    """Soma `sound` em `out` a partir da amostra `start`, cortando o que sobrar."""
    if start >= len(out):
        return
    end = min(len(out), start + len(sound))
    out[start:end] += sound[: end - start]


# --- filtros (resposta de módulo, aplicada pela FFT ou por quadro) ---------------------

def frequencies(size):
    return np.fft.rfftfreq(size, 1.0 / RATE)


def highpass(f, cutoff, order=2):
    return 1.0 / np.sqrt(1.0 + (cutoff / np.maximum(f, 1e-3)) ** (2 * order))


def lowpass(f, cutoff, order=2):
    return 1.0 / np.sqrt(1.0 + (f / cutoff) ** (2 * order))


def bandpass(f, low, high, order=2):
    return highpass(f, low, order) * lowpass(f, high, order)


def bell(f, center, gain_db, octaves=1.0):
    x = np.log2(np.maximum(f, 1.0) / center) / octaves
    return 1.0 + (db(gain_db) - 1.0) * np.exp(-0.5 * x * x)


def band_shape(f, center, octaves):
    """Faixa em torno de `center`, gaussiana em oitavas."""
    x = np.log2(np.maximum(f, 1.0) / center) / octaves
    return np.exp(-0.5 * x * x)


def resonance(f, center, width):
    """Ressonador de dois polos (um formante): 1 em 0 Hz, pico de center/width no centro."""
    return center * center / np.sqrt((center * center - f * f) ** 2 + (width * f) ** 2)


def shape(signal, response, pad=8192):
    """Filtro de fase zero: multiplica o espectro inteiro por `response(f)`."""
    size = 1 << (len(signal) + pad - 1).bit_length()
    spectrum = np.fft.rfft(signal, size) * response(frequencies(size))
    return np.fft.irfft(spectrum, size)[: len(signal)]


def convolve(signal, kernel):
    size = 1 << (len(signal) + len(kernel) - 1).bit_length()
    out = np.fft.irfft(np.fft.rfft(signal, size) * np.fft.rfft(kernel, size), size)
    return out[: len(signal) + len(kernel) - 1]


# --- STFT: filtro que muda no tempo (formantes, passa-banda que anda) -------------------

def hann(size):
    return 0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(size) / size)


def frame_centers(length, size, hop):
    """Amostra central de cada quadro do stft(), no tempo do sinal."""
    count = 1 + (length + 2 * size) // hop
    return np.clip(np.arange(count) * hop - size // 2, 0, length - 1)


def stft(signal, size, hop):
    padded = np.concatenate([np.zeros(size), signal, np.zeros(2 * size)])
    count = 1 + (len(signal) + 2 * size) // hop
    index = hop * np.arange(count)[:, None] + np.arange(size)[None, :]
    return np.fft.rfft(padded[index] * hann(size), axis=1)


def istft(spectrum, length, size, hop):
    frames = np.fft.irfft(spectrum, size, axis=1) * hann(size)
    out = np.zeros(hop * (len(frames) - 1) + size)
    for i, frame in enumerate(frames):
        out[i * hop : i * hop + size] += frame
    # Hann na análise e na síntese: a soma dos quadrados é 3·size/(8·hop) por amostra.
    out /= 3.0 * size / (8.0 * hop)
    return out[size : size + length]


def formant_response(f, formants, widths):
    """Produto dos ressonadores: `formants` e `widths` com forma (quadros, k)."""
    response = np.ones((formants.shape[0], len(f)))
    for k in range(formants.shape[1]):
        response *= resonance(f[None, :], formants[:, k : k + 1], widths[:, k : k + 1])
    return response


# --- fonte de voz -----------------------------------------------------------------------

def glottal(f0, open_q=0.55, close_q=0.14, phase=0.0):
    """Trem de pulsos glotais (Rosenberg) derivado (radiação dos lábios), de amplitude ~1."""
    cycle = (np.cumsum(f0) / RATE + phase) % 1.0
    rise = 0.5 * (1.0 - np.cos(np.pi * np.minimum(cycle / open_q, 1.0)))
    fall = np.cos(0.5 * np.pi * np.clip((cycle - open_q) / close_q, 0.0, 1.0))
    pulse = np.where(cycle < open_q, rise, fall)
    slope = np.diff(pulse, prepend=pulse[0]) * RATE / np.maximum(f0, 1.0)
    return slope / (np.max(np.abs(slope)) + 1e-12)


VOWELS = {  # F1..F4 em Hz, voz adulta grave
    "a": (760, 1280, 2550, 3500),
    "e": (450, 1950, 2600, 3500),
    "E": (590, 1750, 2550, 3500),
    "i": (300, 2250, 3000, 3700),
    "o": (460, 880, 2500, 3400),
    "O": (600, 960, 2500, 3400),
    "u": (330, 780, 2350, 3300),
}
VOWEL_KEYS = list(VOWELS)
VOWEL_TABLE = np.array([VOWELS[k] for k in VOWEL_KEYS], dtype=float)
WIDTHS = (80.0, 100.0, 140.0, 220.0)


# --- arquivo ---------------------------------------------------------------------------

def to_pcm(signal):
    peak = np.max(np.abs(signal)) or 1.0
    return np.round(signal / peak * db(PEAK_DB) * 32767.0).astype("<i2")


def write_wav(name, signal, loop=False):
    """Normaliza o pico em PEAK_DB e grava. Laço: bloco `smpl` com o arquivo inteiro."""
    pcm = to_pcm(signal if loop else fade(signal))
    body = struct.pack("<4sIHHIIHH", b"fmt ", 16, 1, 1, RATE, RATE * 2, 2, 16)
    if loop:
        # Laço para a frente de 0 até o fim; o Godot lê o fim como `loop_end` (= amostras).
        body += struct.pack("<4sI9I", b"smpl", 36 + 24, 0, 0, round(1e9 / RATE), 60, 0, 0, 0, 1, 0)
        body += struct.pack("<6I", 0, 0, 0, len(pcm), 0, 0)
    body += struct.pack("<4sI", b"data", len(pcm) * 2) + pcm.tobytes()
    path = os.path.join(OUT, name + ".wav")
    with open(path, "wb") as f:
        f.write(struct.pack("<4sI4s", b"RIFF", 4 + len(body), b"WAVE") + body)
    return pcm


def seam(pcm):
    """Salto da emenda (em desvios-padrão do passo entre amostras) e diferença de RMS (dB)."""
    x = pcm.astype(float)
    step = rms(np.diff(x))
    probe = samples(LOOP_PROBE)
    return abs(x[-1] - x[0]) / step, abs(20.0 * np.log10(rms(x[-probe:]) / rms(x[:probe])))


def seamless(signal, length, overlap, search):
    """Laço de `length` amostras: o fim faz crossfade (potência constante) com o começo.

    O sinal tem `length + overlap + search` amostras: o começo do laço anda de 10 em 10 ms
    dentro de `search` até a emenda sair limpa (passo comum e RMS parecido nos 50 ms).
    """
    k = np.arange(overlap) / overlap
    best = None
    for start in range(0, search + 1, samples(0.01)):
        part = signal[start : start + length + overlap]
        loop = part[:length].copy()
        loop[:overlap] = part[:overlap] * np.sin(0.5 * np.pi * k) + part[length:] * np.cos(0.5 * np.pi * k)
        jump, gap = seam(loop)
        score = jump / 2.5 + gap
        if best is None or score < best[0]:
            best = (score, loop)
        if jump <= 2.0 and gap <= 0.75:
            return loop
    return best[1]


# --- trânsito --------------------------------------------------------------------------

def traffic_loop():
    rng = rng_for("traffic_loop")
    length, overlap, search = samples(20.0), samples(1.5), samples(0.6)
    total = length + overlap + search
    x = times(total)
    # Rumor: ruído marrom (1/f de amplitude) entre 25 e ~600 Hz.
    rumble = shape(rng.standard_normal(total),
                   lambda f: (40.0 / np.maximum(f, 20.0)) * bandpass(f, 25.0, 600.0, 2))
    rumble /= rms(rumble)
    # Pneus ao longe: chiado de 400 Hz a 2,2 kHz, bem baixo.
    hiss = shape(rng.standard_normal(total), lambda f: bandpass(f, 400.0, 2200.0, 2))
    hiss *= 0.16 / rms(hiss) * (1.0 + 0.5 * smooth_noise(rng, total, 3.0))
    # Motores parados ao longe (ônibus, caminhão): harmônicos graves que vêm e vão.
    hum = np.zeros(total)
    for base, gain in ((47.0, 0.28), (61.0, 0.2)):
        f0 = base * (1.0 + 0.025 * smooth_noise(rng, total, 4.0))
        phase = 2.0 * np.pi * np.cumsum(f0) / RATE
        tone = sum(np.sin(h * phase + rng.uniform(0, 2 * np.pi)) / h ** 1.2 for h in range(1, 9))
        swell = 0.5 + 0.5 * np.sin(2.0 * np.pi * x / rng.uniform(7.0, 11.0) + rng.uniform(0, 2 * np.pi))
        hum += gain * tone / rms(tone) * swell ** 2
    hum = shape(hum, lambda f: lowpass(f, 420.0, 2))
    # Ondas de carros passando bem longe: sopros de 250 Hz a 1 kHz.
    swells = np.zeros(total)
    whoosh = shape(rng.standard_normal(total), lambda f: bandpass(f, 250.0, 1000.0, 2))
    whoosh /= rms(whoosh)
    for _ in range(6):
        center = rng.uniform(0.0, total / RATE)
        width = rng.uniform(1.0, 2.0)
        swells += rng.uniform(0.25, 0.5) * np.exp(-0.5 * ((x - center) / width) ** 2)
    swells *= whoosh
    # Ondulação lenta do conjunto, uns ±2 dB.
    wave = 1.0 + 0.18 * np.sin(2 * np.pi * 0.071 * x + rng.uniform(0, 6.3)) + 0.1 * np.sin(2 * np.pi * 0.13 * x + rng.uniform(0, 6.3))
    signal = (rumble + hiss + hum + swells) * wave
    return seamless(signal, length, overlap, search)


def car_pass(name, seconds, engine_hz, speed, closest, tire_band):
    rng = rng_for(name)
    total = samples(seconds)
    x = times(total)
    middle = seconds * 0.5 + rng.uniform(-0.1, 0.1)
    along = speed * (x - middle)
    distance = np.sqrt(closest ** 2 + along ** 2)
    near = closest / distance  # 1 no ponto mais perto
    # Doppler: a frequência ouvida cai quando o carro passa (velocidade radial = d(distância)/dt).
    doppler = 343.0 / (343.0 + speed * along / distance)
    rpm = 1.0 + 0.03 * smooth_noise(rng, total, 0.5)
    phase = 2.0 * np.pi * np.cumsum(engine_hz * doppler * rpm) / RATE
    engine = sum(np.sin(h * phase + rng.uniform(0, 2 * np.pi)) / h ** 0.9 for h in range(1, 14))
    engine /= rms(engine)
    size, hop = 2048, 256
    f = frequencies(size)
    frame = frame_centers(total, size, hop)
    # Pneus: passa-banda que sobe e desce com a distância (e com o Doppler).
    low, high = tire_band
    center = (low + (high - low) * near[frame] ** 2) * doppler[frame]
    tires = stft(rng.standard_normal(total) * near, size, hop) * band_shape(f[None, :], center[:, None], 0.75)
    # Motor: abafado longe, mais aberto no ponto mais perto.
    cutoff = 250.0 + 900.0 * near[frame] ** 2
    motor = stft(engine * near, size, hop) * lowpass(f[None, :], cutoff[:, None], 2)
    # Vento do carro passando: só perto.
    air = stft(rng.standard_normal(total) * near ** 4, size, hop) * bandpass(f[None, :], 900.0, 3500.0, 1)
    out = istft(tires * 1.0 + motor * 0.45 + air * 0.35, total, size, hop)
    out = shape(out, lambda f: lowpass(f, 3000.0, 2) * highpass(f, 30.0, 2))
    return out * np.sin(np.pi * x / seconds) ** 0.5


def horn(name, notes, beeps):
    """Buzina distante: duas notas juntas, timbre de corneta, abafada e com eco dos prédios."""
    rng = rng_for(name)
    seconds = beeps[-1][0] + beeps[-1][1] + 0.18
    total = samples(seconds)
    gate = np.zeros(total)
    for start, length in beeps:
        a, b = samples(start), samples(start + length)
        part = np.zeros(total)
        part[a:b] = 1.0
        gate = np.maximum(gate, part)
    gate = soften(gate, samples(0.012))
    tone = np.zeros(total)
    sag = 1.0 - 0.012 * (1.0 - gate)  # a nota cai um pouco ao soltar
    for note in notes:
        phase = 2.0 * np.pi * np.cumsum(note * sag * (1.0 + 0.002 * smooth_noise(rng, total, 0.05))) / RATE
        tone += sum(np.sin(h * phase) / h for h in range(1, 12) if h * note < 5000.0)
    out = shape(tone * gate, lambda f: lowpass(f, 900.0, 2) * bell(f, 520.0, 4.0, 0.8) * highpass(f, 180.0, 2))
    out += 0.35 * delayed(out, 0.07) + 0.15 * delayed(out, 0.15)
    return out


# --- multidão --------------------------------------------------------------------------

def syllable_track(starts, lengths, count):
    """Para cada amostra: índice da sílaba e posição (0..1) dentro dela (>1 na pausa)."""
    x = times(count)
    index = np.clip(np.searchsorted(starts, x, side="right") - 1, 0, len(starts) - 1)
    position = (x - starts[index]) / lengths[index]
    return index, position


def babble(rng, total, voices, size=2048, hop=512):
    """Murmúrio: `voices` vozes de formantes com vogais sorteadas, sílabas sem palavras."""
    f = frequencies(size)
    frame = frame_centers(total, size, hop)
    seconds = total / RATE
    # Voz falada um pouco mais clara acima de 500 Hz (+3,6 dB/oitava).
    TILT = (np.maximum(f, 500.0) / 500.0) ** 0.6
    spectrum = None
    for _ in range(voices):
        female = rng.random() < 0.45
        base = rng.uniform(175.0, 245.0) if female else rng.uniform(95.0, 140.0)
        scale = rng.uniform(1.10, 1.20) if female else rng.uniform(0.96, 1.04)
        gain = rng.uniform(0.3, 1.0) ** 1.4
        cutoff = rng.uniform(2200.0, 4200.0)
        starts, lengths, vowels, amps, pitch = [], [], [], [], []
        now = -rng.uniform(0.0, 2.5)
        while now < seconds + 0.5:
            spurt_end = now + rng.uniform(0.8, 3.5)
            fall = 0.0
            while now < spurt_end:
                d = rng.uniform(0.13, 0.27)
                starts.append(now)
                lengths.append(d)
                vowels.append(rng.integers(len(VOWEL_KEYS)))
                amps.append(rng.uniform(0.5, 1.0))
                pitch.append(rng.uniform(-1.5, 2.5) - fall)
                fall += 0.22
                now += d
            # Pausa entre frases: depois da última sílaba a posição passa de 1 e a voz cala.
            now += rng.uniform(0.25, 1.4)
        starts = np.array(starts)
        lengths = np.array(lengths)
        amps = np.array(amps)
        index, position = syllable_track(starts, lengths, total)
        inside = position < 1.0
        p = np.clip(position, 0.0, 1.0)
        envelope = np.where(inside, amps[index] * np.sin(np.pi * p) ** 0.6, 0.0)
        # Consoante de ruído no começo de algumas sílabas.
        onset = np.where(inside & (position < 0.18), np.sin(np.pi * np.clip(position / 0.18, 0, 1)), 0.0)
        has_onset = rng.random(len(starts)) < 0.55
        onset *= has_onset[index] * amps[index]
        centers = starts + lengths * 0.5
        semitones = soften(np.interp(times(total), centers, np.array(pitch)), samples(0.05))
        f0 = base * 2.0 ** (semitones / 12.0) * (1.0 + 0.01 * smooth_noise(rng, total, 0.02))
        source = glottal(f0, 0.6, 0.18, rng.random()) * envelope
        noise = rng.standard_normal(total)
        source += noise * (0.05 * envelope + 0.22 * onset)
        vowel_index = np.array(vowels)[np.clip(np.searchsorted(starts, frame / RATE, side="right") - 1, 0, len(starts) - 1)]
        formants = soften(VOWEL_TABLE[vowel_index] * scale, 3)
        widths = np.tile(np.array(WIDTHS) * 1.15, (len(frame), 1))
        response = formant_response(f, formants, widths) * (lowpass(f, cutoff, 2) * TILT)[None, :]
        part = stft(source * gain, size, hop) * response
        spectrum = part if spectrum is None else spectrum + part
    return istft(spectrum, total, size, hop)


def crowd_loop():
    rng = rng_for("crowd_loop")
    length, overlap, search = samples(12.0), samples(1.0), samples(0.6)
    total = length + overlap + search
    voices = babble(rng, total, 40)
    voices /= rms(voices)
    # Fundo difuso da praça: ruído rosa de 200 Hz a 2,5 kHz, ondulando devagar.
    bed = shape(rng.standard_normal(total), lambda f: bandpass(f, 200.0, 2500.0, 2) / np.sqrt(np.maximum(f, 50.0)))
    bed *= 0.3 / rms(bed) * (1.0 + 0.3 * smooth_noise(rng, total, 2.0))
    signal = shape(voices + bed, lambda f: bandpass(f, 140.0, 3400.0, 2))
    return seamless(signal, length, overlap, search)


# Vogais gritadas: o esforço sobe o F1 e o F2 em relação à fala (tabela VOWELS).
SHOUT_U = np.array([430.0, 960.0, 2500.0, 3500.0])
SHOUT_O = np.array([640.0, 1120.0, 2700.0, 3600.0])
SHOUT_E = np.array([620.0, 2000.0, 2750.0, 3600.0])


def crowd_cheer(name, seconds, voices, whistles):
    """Grito da torcida: o murmúrio sobe rápido e vira um "uôô" agudo que cai no fim."""
    rng = rng_for(name)
    total = samples(seconds)
    x = times(total)
    size, hop = 2048, 256
    f = frequencies(size)
    frame = frame_centers(total, size, hop)
    frame_t = frame / RATE
    # Voz apertada de grito: mais agudos acima de 600 Hz (+4 dB/oitava).
    pressed = (np.maximum(f, 600.0) / 600.0) ** 0.66
    spectrum = None
    for _ in range(voices):
        female = rng.random() < 0.45
        base = rng.uniform(360.0, 480.0) if female else rng.uniform(220.0, 300.0)
        scale = rng.uniform(1.08, 1.18) if female else rng.uniform(0.97, 1.05)
        gain = rng.uniform(0.35, 1.0) ** 1.3
        start = rng.uniform(0.06, 0.32)
        attack = rng.uniform(0.12, 0.25)
        release_at = seconds - rng.uniform(0.85, 1.35)
        release = rng.uniform(0.55, 0.9)
        # Envelope: sobe rápido, segura, cai até o fim.
        up = np.clip((x - start) / attack, 0.0, 1.0)
        down = np.exp(-np.maximum(x - release_at, 0.0) / (release / 3.0))
        envelope = np.sin(0.5 * np.pi * up) ** 2 * down * (1.0 + 0.08 * smooth_noise(rng, total, 0.08))
        # Altura: entra de baixo (+4 st em 0,18 s), vibrato de grito e cai 6 st no fim.
        scoop = -4.0 * np.exp(-np.maximum(x - start, 0.0) / 0.07)
        droop = -6.0 * np.clip((x - release_at) / release, 0.0, 1.0) ** 1.5
        vibrato = 0.3 * np.sin(2 * np.pi * rng.uniform(4.8, 6.2) * x + rng.uniform(0, 6.3))
        drift = 0.6 * smooth_noise(rng, total, 0.3)
        f0 = base * 2.0 ** ((scoop + droop + vibrato + drift) / 12.0)
        source = glottal(f0, 0.45, 0.12, rng.random()) * envelope
        source += rng.standard_normal(total) * 0.12 * envelope
        # Vogal: "u" que abre em "ô" (alguns gritam "ê").
        turn = start + rng.uniform(0.18, 0.35)
        mix = np.clip((frame_t - turn) / 0.12, 0.0, 1.0)[:, None]
        target = SHOUT_E if rng.random() < 0.15 else SHOUT_O
        formants = (SHOUT_U[None, :] * (1.0 - mix) + target[None, :] * mix) * scale
        widths = np.tile(np.array(WIDTHS) * 1.25, (len(frame), 1))
        response = formant_response(f, formants, widths) * (lowpass(f, rng.uniform(2800.0, 4500.0), 2) * pressed)[None, :]
        part = stft(source * gain, size, hop) * response
        spectrum = part if spectrum is None else spectrum + part
    shout = istft(spectrum, total, size, hop)
    shout /= rms(shout)
    # O murmúrio de antes, que sobe e some debaixo do grito.
    murmur = babble(rng, total, 16)
    murmur *= 0.8 / rms(murmur)
    murmur *= np.clip(0.45 + x / 0.3, 0.0, 1.0) * np.exp(-np.maximum(x - 0.3, 0.0) / 0.35)
    # Fôlego do grito: ruído de 300 Hz a 3 kHz com o envelope do conjunto.
    body = soften(np.abs(shout), samples(0.08))
    breath = shape(rng.standard_normal(total), lambda f: bandpass(f, 300.0, 3000.0, 2))
    breath *= 0.35 / rms(breath) * body / (np.max(body) + 1e-12)
    out = shout + murmur + breath
    # Assobios de torcedor: "fiu" que sobe (e "fiu-fiu").
    for start, length, low, high in whistles:
        n = samples(length)
        y = times(n)
        glide = low * (high / low) ** np.sin(0.5 * np.pi * y / length)
        tone = np.sin(2 * np.pi * np.cumsum(glide * (1.0 + 0.004 * np.sin(2 * np.pi * 7.0 * y))) / RATE)
        tone *= np.sin(np.pi * y / length) ** 0.8 * 0.22
        place(out, tone, samples(start))
    out = shape(out, lambda f: bandpass(f, 150.0, 5000.0, 2))
    return out * np.clip((seconds - x) / 0.05, 0.0, 1.0)


def applause():
    """Aplauso: centenas de estalos curtos, com densidade que sobe e cai."""
    rng = rng_for("crowd_applause")
    seconds = 1.5
    total = samples(seconds)
    # Moldes de palma: estalo de ruído com ressonância sorteada e um corpo grave.
    templates = []
    for _ in range(40):
        n = samples(0.03)
        y = times(n)
        burst = rng.standard_normal(n) * np.exp(-y / rng.uniform(0.0012, 0.003))
        center = rng.uniform(900.0, 2600.0)
        thump = rng.uniform(250.0, 450.0)
        clap = shape(burst, lambda f: band_shape(f, center, 0.9) + 0.5 * highpass(f, 2500.0, 1) * lowpass(f, 9000.0, 2)
                     + 0.4 * band_shape(f, thump, 0.5), pad=1024)
        templates.append(clap / np.max(np.abs(clap)))
    # Densidade: sobe em 0,15 s, segura até 0,5 s e cai até 1,4 s.
    x = times(total)
    rate = 420.0 * np.clip(x / 0.15, 0.0, 1.0) * np.where(x < 0.5, 1.0, np.exp(-(x - 0.5) / 0.2))
    out = np.zeros(total)
    expected = np.cumsum(rate) / RATE
    count = int(expected[-1])
    moments = np.interp(np.sort(rng.uniform(0.0, expected[-1], count)), expected, x)
    for moment in moments:
        clap = templates[rng.integers(len(templates))]
        place(out, clap * rng.uniform(0.25, 1.0) ** 1.5, samples(moment))
    # Sala da praça: cauda curta de reverberação.
    n = samples(0.4)
    tail = rng.standard_normal(n) * np.exp(-times(n) / 0.07)
    tail = shape(tail, lambda f: bandpass(f, 300.0, 6000.0, 2), pad=1024)
    tail /= np.sqrt(np.sum(tail ** 2))
    out = out + 0.3 * convolve(out, tail)[:total]
    out = shape(out, lambda f: bandpass(f, 180.0, 10000.0, 2))
    return out * np.clip((seconds - x) / 0.12, 0.0, 1.0)


def shutter(name, gap, pitch):
    """Clique de câmera de celular: duas batidas curtas ("clique-claque")."""
    rng = rng_for(name)
    total = samples(gap + 0.054)
    out = np.zeros(total)
    for start, level, tone in ((0.006, 1.0, pitch), (0.006 + gap, 0.7, pitch * 0.82)):
        n = samples(0.035)
        y = times(n)
        tick = rng.standard_normal(n) * np.exp(-y / 0.0006)
        tick = shape(tick, lambda f: highpass(f, 2000.0, 2), pad=1024)
        ring = np.sin(2 * np.pi * tone * y) * np.exp(-y / 0.004) * 0.6
        body = np.sin(2 * np.pi * tone * 0.42 * y) * np.exp(-y / 0.006) * 0.35
        click = tick / np.max(np.abs(tick)) + ring + body
        # Pico de cada batida normalizado: a segunda sai sempre 0,7 da primeira.
        place(out, level * click / np.max(np.abs(click)), samples(start))
    return shape(out, lambda f: highpass(f, 400.0, 2))


# --- locutor ---------------------------------------------------------------------------

LOCI = {
    "lab": (260, 900, 2300, 3300),
    "alv": (260, 1700, 2600, 3400),
    "vel": (260, 1950, 2350, 3300),
    "pal": (260, 1950, 2550, 3300),
}
CONSONANTS = {
    "p": dict(kind="stop", voiced=False, place="lab", burst=(1100.0, 1.6)),
    "t": dict(kind="stop", voiced=False, place="alv", burst=(3300.0, 0.9)),
    "k": dict(kind="stop", voiced=False, place="vel", burst=(2000.0, 0.6)),
    "b": dict(kind="stop", voiced=True, place="lab", burst=(1000.0, 1.6)),
    "d": dict(kind="stop", voiced=True, place="alv", burst=(3200.0, 0.9)),
    "g": dict(kind="stop", voiced=True, place="vel", burst=(1900.0, 0.6)),
    "s": dict(kind="fric", voiced=False, place="alv", band=(4000.0, 0.7), length=0.075, level=1.0),
    "x": dict(kind="fric", voiced=False, place="pal", band=(2700.0, 0.6), length=0.075, level=1.0),
    "f": dict(kind="fric", voiced=False, place="lab", band=(2800.0, 1.6), length=0.065, level=0.4),
    "z": dict(kind="fric", voiced=True, place="alv", band=(4000.0, 0.7), length=0.065, level=0.7),
    "v": dict(kind="fric", voiced=True, place="lab", band=(2600.0, 1.6), length=0.055, level=0.35),
    "m": dict(kind="nasal", formants=(250, 1100, 2300, 3300), length=0.055),
    "n": dict(kind="nasal", formants=(250, 1650, 2500, 3400), length=0.055),
    "l": dict(kind="liquid", formants=(360, 1000, 2700, 3400), length=0.05),
    "r": dict(kind="tap", formants=(300, 1650, 2500, 3400), length=0.022),
}
NASAL_WIDTHS = (110.0, 200.0, 260.0, 300.0)
# Frases em sílabas inventadas (CV ou CVC), sem palavra de língua nenhuma. Hífen separa
# sílabas, espaço separa grupos, apóstrofo marca a tônica; a última tônica é a penúltima
# sílaba da frase (o acento do locutor). E = é, O = ó, x = "ch".
LINES = [
    "zo-ve-ku ta-ri-'vun-de",
    "ke-'lu-ma zu-'vek-ti",
    "bi-'xu-ne do-ro-'kE-li za-'vun-to",
    "na-'ru-vi ru-zin-'te-mo",
    "'xe-vu ka-mO-'zu-re",
    "ti-'van-du-ke po-'lu-xa 'gO-ni",
]
HYPE_LINES = [
    "ve-'ki-ru zen-ti-'ka-zo",
    "'ku-ne-ma ve-zi-'lo-ta",
]


def parse(text):
    syllables = []
    words = text.split()
    for w, word in enumerate(words):
        parts = word.split("-")
        for s, part in enumerate(parts):
            stressed = part.startswith("'")
            part = part.lstrip("'")
            v = next(i for i, c in enumerate(part) if c in VOWELS)
            onset, vowel, coda = part[:v], part[v], part[v + 1 :]
            assert len(onset) <= 1 and len(coda) <= 1, "só CV ou CVC: " + part
            assert all(c in CONSONANTS for c in onset + coda), part
            syllables.append(dict(onset=onset, vowel=vowel, coda=coda, stressed=stressed,
                                  word=w, first=s == 0))
    assert syllables[-2]["stressed"], "a frase acentua a penúltima sílaba: " + text
    return syllables


def consonant_segments(letter, vowel, coda, speed):
    """Segmentos de uma consoante: [duração, F, larguras, voz, aspiração, fricção, faixa]."""
    c = CONSONANTS[letter]
    kind = c["kind"]
    widths = WIDTHS
    if kind == "stop":
        locus = LOCI[c["place"]]
        segs = [[(0.035 if c["voiced"] else 0.045) * speed, locus, widths, 0.1 if c["voiced"] else 0.0, 0.0, 0.0, c["burst"]]]
        segs.append([0.008, locus, widths, 0.25 if c["voiced"] else 0.0, 0.0, 0.5 if coda else 1.0, c["burst"]])
        if not coda:
            if c["voiced"]:
                segs.append([0.006, vowel, widths, 0.5, 0.0, 0.0, c["burst"]])
            else:
                segs.append([0.026 * speed, vowel, widths, 0.0, 0.55, 0.0, c["burst"]])
        return segs
    if kind == "fric":
        locus = LOCI[c["place"]]
        return [[c["length"] * speed, locus, widths, 0.45 if c["voiced"] else 0.0, 0.0, c["level"], c["band"]]]
    if kind == "nasal":
        return [[c["length"] * speed, c["formants"], NASAL_WIDTHS, 0.42, 0.0, 0.0, (3000.0, 1.0)]]
    if kind == "liquid":
        return [[c["length"] * speed, c["formants"], widths, 0.7, 0.0, 0.0, (3000.0, 1.0)]]
    return [[c["length"], c["formants"], widths, 0.3, 0.0, 0.0, (3000.0, 1.0)]]


def announcer(name, text, hype):
    """Frase do locutor: pulso glotal com vibrato filtrado pelos formantes de cada sílaba,
    consoantes de ruído curto, entonação de locutor e o "alto-falante de praça"."""
    rng = rng_for(name)
    syllables = parse(text)
    speed = 0.82 if hype else 1.0
    last = len(syllables) - 1
    segments = []  # [duração, F, larguras, voz, aspiração, fricção, faixa, ganho]
    vowel_marks = []  # (início, fim, sílaba)
    clock = 0.04
    segments.append([0.04, VOWELS[syllables[0]["vowel"]], WIDTHS, 0.0, 0.0, 0.0, (3000.0, 1.0), 0.0])
    for i, s in enumerate(syllables):
        main = i == last - 1
        final = i == last
        gain = 1.15 if main else (1.0 if s["stressed"] else 0.8)
        if final and not hype:
            gain = 0.72
        if s["first"] and i > 0:
            pause = 0.06 * speed
            segments.append([pause, VOWELS[s["vowel"]], WIDTHS, 0.0, 0.0, 0.0, (3000.0, 1.0), 0.0])
            clock += pause
        vowel = VOWELS[s["vowel"]]
        if s["onset"]:
            for seg in consonant_segments(s["onset"], vowel, False, speed):
                segments.append(seg + [gain])
                clock += seg[0]
        length = 0.085 * speed * (1.45 if s["stressed"] else 1.0) * (1.12 if main else 1.0)
        if final:
            length *= 6.0 if hype else 1.3
        segments.append([length, vowel, WIDTHS, 1.0, 0.03, 0.0, (3000.0, 1.0), gain])
        vowel_marks.append((clock, clock + length, i))
        clock += length
        if s["coda"]:
            for seg in consonant_segments(s["coda"], vowel, True, speed):
                segments.append(seg + [gain])
                clock += seg[0]
    segments.append([0.06, VOWELS[syllables[-1]["vowel"]], WIDTHS, 0.0, 0.0, 0.0, (3000.0, 1.0), 0.0])
    total = samples(sum(seg[0] for seg in segments))

    voice = np.zeros(total)
    breath = np.zeros(total)
    friction = np.zeros(total)
    formants = np.zeros((total, 4))
    widths = np.zeros((total, 4))
    band = np.zeros((total, 2))
    start = 0
    for length, form, width, v, asp, fric, fband, gain in segments:
        end = min(total, start + samples(length))
        voice[start:end] = v * gain
        breath[start:end] = asp * gain
        friction[start:end] = fric * gain
        formants[start:end] = form
        widths[start:end] = width
        band[start:end] = fband
        start = end
    voice = soften(voice, samples(0.012))
    breath = soften(breath, samples(0.006))
    friction = soften(friction, samples(0.004))
    formants = soften(formants, samples(0.04))
    widths = soften(widths, samples(0.02))
    band = soften(band, samples(0.01))

    # Entonação: a frase sobe e desce, as tônicas sobem, a penúltima é o pico; no fim cai
    # (ou, empolgado, a última sílaba esticada sobe mais e desce).
    marks, targets = [], []
    for k, (a, b, i) in enumerate(vowel_marks):
        s = syllables[i]
        semitone = 1.0 - 0.3 * k
        if s["stressed"]:
            semitone += 2.8
        if i == last - 2:
            semitone += 0.8
        if i == last - 1:
            semitone = 7.5 if hype else 5.5
        if i == last:
            if hype:
                marks += [a, a + 0.4 * (b - a)]
                targets += [5.0, 8.0]
                marks.append(b)
                targets.append(1.0)
                continue
            semitone = -2.2
        marks.append((a + b) * 0.5)
        targets.append(semitone)
    x = times(total)
    semitones = soften(np.interp(x, np.array(marks), np.array(targets)), samples(0.06))
    depth = 0.18 + (0.35 * np.clip((x - vowel_marks[-1][0]) / 0.3, 0.0, 1.0) if hype else 0.0)
    semitones += depth * np.sin(2.0 * np.pi * 5.6 * x) + 0.12 * smooth_noise(rng, total, 0.03)
    f0 = (158.0 if hype else 128.0) * 2.0 ** (semitones / 12.0)

    source = glottal(f0, 0.45 if hype else 0.5, 0.12) * voice * (1.0 + 0.05 * smooth_noise(rng, total, 0.01))
    source += rng.standard_normal(total) * (0.35 * breath + 0.025 * voice)
    hiss = rng.standard_normal(total) * friction * 0.3

    size, hop = 1024, 128
    f = frequencies(size)
    frame = frame_centers(total, size, hop)
    response = formant_response(f, formants[frame], widths[frame])
    fric_response = band_shape(f[None, :], band[frame, 0:1], band[frame, 1:2]) * highpass(f, 900.0, 2)[None, :]
    speech = istft(stft(source, size, hop) * response + stft(hiss, size, hop) * fric_response, total, size, hop)
    return loudspeaker(speech, rng)


def loudspeaker(speech, rng):
    """Alto-falante de praça: passa-banda 300 Hz–3,5 kHz, saturação leve, eco de ~90 ms e
    uma cauda de reverberação simples."""
    # Corneta: corta fora da faixa e realça os agudos da voz (+3,6 dB/oitava e um pico em 2,3 kHz).
    x = shape(speech, lambda f: bandpass(f, 300.0, 3500.0, 4) * bell(f, 2300.0, 5.0, 0.8)
              * (np.clip(f, 300.0, 3500.0) / 1000.0) ** 0.6)
    x /= np.max(np.abs(x))
    x = np.tanh(2.0 * x) / np.tanh(2.0)
    # A saturação cria harmônicos fora da faixa: o alto-falante corta de novo.
    x = shape(x, lambda f: bandpass(f, 290.0, 3500.0, 6))
    tail = samples(0.42)
    y = np.concatenate([x, np.zeros(tail)])
    echo = 0.34 * delayed(y, 0.09) + 0.13 * delayed(y, 0.18) + 0.05 * delayed(y, 0.27)
    n = samples(0.6)
    ir = rng.standard_normal(n) * np.exp(-times(n) / 0.1)
    ir[: samples(0.015)] = 0.0
    ir = shape(ir, lambda f: bandpass(f, 350.0, 3000.0, 2), pad=2048)
    ir /= np.sqrt(np.sum(ir ** 2))
    reverb = convolve(y + echo, ir)[: len(y)]
    out = y + echo + 0.2 * reverb
    end = samples(0.05)
    out[-end:] *= np.linspace(1.0, 0.0, end)
    return out


# --- espectrograma (só para conferir a forma) ------------------------------------------

def spectrogram(path, pcm, title, top=6000.0, size=512, hop=64):
    from PIL import Image, ImageDraw

    x = pcm.astype(float) / 32768.0
    magnitude = np.abs(stft(x, size, hop))
    count = 1 + len(x) // hop
    magnitude = magnitude[(size // 2) // hop : (size // 2) // hop + count]
    level = 20.0 * np.log10(magnitude + 1e-9)
    level = np.clip((level - (level.max() - 70.0)) / 70.0, 0.0, 1.0)
    bins = int(top / (RATE / size))
    image = level[:, :bins].T[::-1]
    stops = np.array([0.0, 0.25, 0.5, 0.75, 1.0])
    colors = np.array([[0, 0, 4], [60, 15, 110], [180, 40, 100], [250, 140, 40], [252, 252, 190]], dtype=float)
    rgb = np.stack([np.interp(image, stops, colors[:, c]) for c in range(3)], axis=-1).astype(np.uint8)
    width, height = int(np.clip(len(x) / RATE * 400, 500, 1400)), 420
    plot = Image.fromarray(rgb, "RGB").resize((width, height), Image.BILINEAR)
    left, bottom, head = 62, 30, 26
    canvas = Image.new("RGB", (width + left + 10, height + bottom + head), (16, 16, 20))
    canvas.paste(plot, (left, head))
    draw = ImageDraw.Draw(canvas)
    draw.text((left, 6), title, fill=(230, 230, 230))
    for hz in (300, 1000, 2000, 3500, 5000):
        y = head + int(height * (1.0 - hz / top))
        for xx in range(left, left + width, 8):
            draw.line([(xx, y), (xx + 3, y)], fill=(200, 200, 200))
        draw.text((4, y - 6), "%d Hz" % hz, fill=(220, 220, 220))
    seconds = len(x) / RATE
    step = 0.5 if seconds <= 4.0 else 1.0
    tick = 0.0
    while tick <= seconds + 1e-6:
        xx = left + int(width * tick / seconds)
        draw.line([(xx, head + height), (xx, head + height + 5)], fill=(220, 220, 220))
        draw.text((xx - 8, head + height + 8), "%.1fs" % tick, fill=(220, 220, 220))
        tick += step
    canvas.save(path)


def report(name, pcm):
    x = pcm.astype(float) / 32768.0
    spectrum = np.abs(np.fft.rfft(x)) ** 2
    f = frequencies(len(x))
    edges = (0, 150, 300, 1000, 3500, 8000, RATE / 2 + 1)
    energy = [spectrum[(f >= a) & (f < b)].sum() for a, b in zip(edges[:-1], edges[1:])]
    share = " ".join("%3.0f%%" % (100.0 * e / sum(energy)) for e in energy)
    peak = 20.0 * np.log10(np.max(np.abs(x)))
    loud = 20.0 * np.log10(rms(x))
    print("%-20s %5.2f s  pico %5.1f dBFS  RMS %5.1f dBFS  | <150 150-300 300-1k 1k-3,5k 3,5k-8k >8k: %s"
          % (name, len(x) / RATE, peak, loud, share))


def main():
    folder = None
    if "--spectrograms" in sys.argv:
        folder = sys.argv[sys.argv.index("--spectrograms") + 1]
        os.makedirs(folder, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    sounds = [
        ("traffic_loop", traffic_loop, True),
        ("car_pass_1", lambda: car_pass("car_pass_1", 2.4, 37.0, 15.0, 9.0, (480.0, 1150.0)), False),
        ("car_pass_2", lambda: car_pass("car_pass_2", 2.8, 27.0, 12.0, 11.0, (340.0, 820.0)), False),
        ("horn_1", lambda: horn("horn_1", (415.0, 523.0), [(0.0, 0.3)]), False),
        ("horn_2", lambda: horn("horn_2", (370.0, 466.0), [(0.0, 0.13), (0.2, 0.2)]), False),
        ("crowd_loop", crowd_loop, True),
        ("crowd_cheer_1", lambda: crowd_cheer("crowd_cheer_1", 2.9, 40, [(1.0, 0.55, 1800.0, 2900.0)]), False),
        ("crowd_cheer_2", lambda: crowd_cheer("crowd_cheer_2", 3.3, 44, [(0.75, 0.22, 2100.0, 2700.0), (1.05, 0.3, 2000.0, 2900.0)]), False),
        ("crowd_applause", applause, False),
        ("shutter_1", lambda: shutter("shutter_1", 0.055, 4700.0), False),
        ("shutter_2", lambda: shutter("shutter_2", 0.065, 4200.0), False),
        ("shutter_3", lambda: shutter("shutter_3", 0.048, 5200.0), False),
    ]
    for i, text in enumerate(LINES):
        sounds.append(("announcer_%d" % (i + 1), lambda i=i, text=text: announcer("announcer_%d" % (i + 1), text, False), False))
    for i, text in enumerate(HYPE_LINES):
        sounds.append(("announcer_hype_%d" % (i + 1), lambda i=i, text=text: announcer("announcer_hype_%d" % (i + 1), text, True), False))

    size = 0
    for name, make, loop in sounds:
        pcm = write_wav(name, make(), loop)
        size += os.path.getsize(os.path.join(OUT, name + ".wav"))
        report(name, pcm)
        if loop:
            jump, gap = seam(pcm)
            print("%-20s emenda: salto de %.2f desvios do passo, RMS dos 50 ms %.2f dB" % ("", jump, gap))
        if folder:
            wide = name.startswith("announcer")
            spectrogram(os.path.join(folder, name + ".png"), pcm, name + ".wav",
                        size=256 if wide else 1024, hop=32 if wide else 128)
    print("total: %d arquivos, %.2f MB em %s" % (len(sounds), size / 1e6, OUT))


if __name__ == "__main__":
    main()
