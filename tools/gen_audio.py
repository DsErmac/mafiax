"""Synthesised music loops and sound effects (pure Python, no dependencies)."""
import math
import os
import random
import struct
import wave

SR = 22050
OUT_DIR = "assets/audio"
rnd = random.Random(42)


def note(n):
    """MIDI note number -> Hz."""
    return 440.0 * 2 ** ((n - 69) / 12)


def osc(kind, f, t, phase=0.0):
    p = (f * t + phase) % 1.0
    if kind == "sine":
        return math.sin(2 * math.pi * p)
    if kind == "square":
        return 1.0 if p < 0.5 else -1.0
    if kind == "pulse":
        return 1.0 if p < 0.25 else -1.0
    if kind == "saw":
        return 2 * p - 1
    if kind == "tri":
        return 4 * abs(p - 0.5) - 1
    return rnd.uniform(-1, 1)


def env(i, n, a=0.01, d=0.1, s=0.6, r=0.1):
    t = i / SR
    dur = n / SR
    if t < a:
        return t / a
    if t < a + d:
        return 1 - (1 - s) * (t - a) / d
    if t < dur - r:
        return s
    return max(0.0, s * (dur - t) / r)


class Track:
    def __init__(self, seconds):
        self.n = int(seconds * SR)
        self.buf = [0.0] * self.n

    def add(self, start, samples, vol=1.0):
        s = int(start * SR)
        for i, v in enumerate(samples):
            j = s + i
            if j >= self.n:
                j -= self.n  # wrap so loops are seamless
            if 0 <= j < self.n:
                self.buf[j] += v * vol

    def save(self, name, gain=0.9, fade=0.0):
        peak = max(1e-9, max(abs(v) for v in self.buf))
        scale = gain / peak if peak > gain else 1.0
        buf = self.buf
        if fade > 0:
            f = int(fade * SR)
            for i in range(min(f, len(buf))):
                buf[i] *= i / f
                buf[-1 - i] *= i / f
        path = os.path.join(OUT_DIR, name + ".wav")
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * scale)) * 32000)) for v in buf))
        print("wrote", path)


def tone(kind, f, dur, a=0.01, d=0.08, s=0.6, r=0.08, vib=0.0, slide=0.0):
    n = int(dur * SR)
    out = []
    for i in range(n):
        t = i / SR
        ff = f * (1 + slide * t / dur) * (1 + vib * math.sin(2 * math.pi * 5.5 * t))
        out.append(osc(kind, ff, t) * env(i, n, a, d, s, r))
    return out


def kick(vol=1.0):
    n = int(0.22 * SR)
    ph = 0.0
    out = []
    for i in range(n):
        t = i / SR
        f = 120 * math.exp(-t * 18) + 45
        ph += f / SR
        out.append(math.sin(2 * math.pi * ph) * math.exp(-t * 14) * vol)
    return out


def snare(vol=0.6):
    n = int(0.18 * SR)
    return [(rnd.uniform(-1, 1) * 0.8 + math.sin(2 * math.pi * 190 * i / SR) * 0.4) * math.exp(-i / SR * 22) * vol for i in range(n)]


def hat(vol=0.25, open_=False):
    n = int((0.16 if open_ else 0.045) * SR)
    prev = 0.0
    out = []
    for i in range(n):
        x = rnd.uniform(-1, 1)
        hp = x - prev
        prev = x
        out.append(hp * math.exp(-i / SR * (14 if open_ else 70)) * vol)
    return out


def noise_burst(dur, vol=1.0, decay=20, lp=0.0):
    n = int(dur * SR)
    out = []
    y = 0.0
    for i in range(n):
        x = rnd.uniform(-1, 1)
        y = y + lp * (x - y) if lp else x
        out.append(y * math.exp(-i / SR * decay) * vol)
    return out


def sweep(f0, f1, dur, kind="sine", vol=1.0, decay=3.0):
    n = int(dur * SR)
    ph = 0.0
    out = []
    for i in range(n):
        t = i / SR
        f = f0 + (f1 - f0) * (t / dur)
        ph += f / SR
        out.append(osc(kind, ph, 1.0) * math.exp(-t * decay) * vol * min(1, i / 200))
    return out


# --------------------------------------------------------------------------- music

def music(name, bpm, bars, chords, melody_fn, bass_kind="saw", drums=None, pad_kind="tri", arp=None, vol_mel=0.5, swing=0.0):
    beat = 60.0 / bpm
    secs = bars * 4 * beat
    tr = Track(secs)
    for bar in range(bars):
        ch = chords[bar % len(chords)]
        t0 = bar * 4 * beat
        # pad
        for k, nn in enumerate(ch):
            tr.add(t0, tone(pad_kind, note(nn + 12), 4 * beat, a=0.4, d=0.4, s=0.55, r=0.6), 0.12)
        # bass
        root = ch[0] - 12
        for b in range(8):
            if (b % 2 == 0) or rnd.random() < 0.0:
                tr.add(t0 + b * beat / 2, tone(bass_kind, note(root + (12 if b in (3, 7) and swing else 0)), beat * 0.45, a=0.005, d=0.05, s=0.5, r=0.05), 0.22)
        # arpeggio
        if arp:
            seq = [ch[(i * arp) % len(ch)] + 12 * (i % 3 // 2) for i in range(16)]
            for i, nn in enumerate(seq):
                tr.add(t0 + i * beat / 4, tone("sine", note(nn + 12), beat * 0.24, a=0.008, d=0.07, s=0.2, r=0.07), 0.055)
        # melody
        for (off, nn, ln) in melody_fn(bar, ch):
            tr.add(t0 + off * beat, tone("tri", note(nn), ln * beat * 0.92, a=0.025, d=0.14, s=0.42, r=0.14, vib=0.003), vol_mel * 0.35)
        # drums
        if drums:
            drums(tr, t0, beat, bar)
    return tr


def drums_basic(tr, t0, beat, bar):
    for b in range(4):
        tr.add(t0 + b * beat, kick(), 0.55)
        tr.add(t0 + b * beat + beat / 2, hat(), 0.5)
        if b in (1, 3):
            tr.add(t0 + b * beat, snare(), 0.55)


def drums_soft(tr, t0, beat, bar):
    tr.add(t0, kick(), 0.5)
    tr.add(t0 + 2 * beat, kick(), 0.4)
    for b in range(8):
        tr.add(t0 + b * beat / 2, hat(0.18), 0.4)


def drums_tense(tr, t0, beat, bar):
    for b in range(8):
        tr.add(t0 + b * beat / 2, kick(0.8), 0.45 if b % 2 == 0 else 0.25)
        tr.add(t0 + b * beat / 2 + beat / 4, hat(0.3), 0.4)
    tr.add(t0 + 3 * beat, snare(), 0.5)


def menu_music():
    ch = [[60, 64, 67], [57, 60, 64], [65, 69, 72], [62, 67, 71]]
    scale = [72, 74, 76, 79, 81, 84]

    def mel(bar, c):
        r = random.Random(bar * 7 + 1)
        out = []
        pos = 0.0
        while pos < 4:
            ln = r.choice([0.5, 0.5, 1.0, 1.5])
            if pos + ln > 4:
                ln = 4 - pos
            if r.random() > 0.2:
                out.append((pos, r.choice(scale), ln))
            pos += ln
        return out

    t = music("menu", 88, 12, ch, mel, "tri", drums_soft, pad_kind="sine", arp=1, vol_mel=0.42)
    t.save("music_menu", fade=0.03)


def day_music():
    ch = [[62, 66, 69], [59, 62, 66], [67, 71, 74], [64, 67, 71]]
    scale = [74, 76, 78, 81, 83, 86]

    def mel(bar, c):
        r = random.Random(bar * 11 + 3)
        out = []
        for b in range(4):
            if r.random() > 0.25:
                out.append((b + 0.0, r.choice(scale), 0.5))
            if r.random() > 0.5:
                out.append((b + 0.5, r.choice(scale), 0.5))
        return out

    t = music("day", 98, 12, ch, mel, "tri", drums_basic, pad_kind="sine", arp=2, vol_mel=0.38, swing=1.0)
    t.save("music_day", fade=0.03)


def night_music():
    ch = [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 56, 59]]
    scale = [69, 72, 76, 77, 81]

    def mel(bar, c):
        r = random.Random(bar * 5 + 9)
        if bar % 2 == 0:
            return [(0.0, r.choice(scale), 1.5), (2.0, r.choice(scale), 2.0)]
        return [(1.0, r.choice(scale), 1.0)]

    t = music("night", 68, 12, ch, mel, "sine", drums_soft, pad_kind="tri", vol_mel=0.32)
    t.save("music_night", fade=0.03)


def vote_music():
    ch = [[57, 60, 63], [57, 60, 63], [56, 59, 62], [55, 58, 62]]

    def mel(bar, c):
        return [(0.0, 81, 0.5), (0.5, 80, 0.5), (1.0, 81, 0.5), (2.0, 84, 0.5), (3.0, 83, 1.0)] if bar % 2 == 0 else [(0.0, 76, 1.0), (2.0, 77, 1.0)]

    t = music("vote", 108, 8, ch, mel, "tri", drums_tense, pad_kind="tri", arp=1, vol_mel=0.40)
    t.save("music_vote", fade=0.03)


# --------------------------------------------------------------------------- sfx

def sfx(name, parts, dur, gain=0.85):
    tr = Track(dur)
    for (start, samples, vol) in parts:
        tr.add(start, samples, vol)
    tr.n = int(dur * SR)
    tr.buf = tr.buf[:tr.n]
    tr.save(name, gain=gain)


def make_sfx():
    sfx("sfx_click", [(0, sweep(240, 130, 0.08, "sine", 0.75, 24), 0.65), (0, noise_burst(0.045, 0.25, 65, 0.25), 0.18)], 0.10, 0.55)
    sfx("sfx_hover", [(0, tone("tri", note(76), 0.08, a=0.01, d=0.04, s=0.16, r=0.03), 0.24)], 0.09, 0.45)
    sfx("sfx_back", [(0, tone("tri", note(67), 0.11, a=0.005, d=0.05, s=0.22, r=0.05), 0.33), (0.08, tone("tri", note(62), 0.13, a=0.005, d=0.05, s=0.18, r=0.06), 0.28)], 0.23, 0.55)
    sfx("sfx_confirm", [(0, tone("tri", note(60), 0.21, a=0.01, d=0.1, s=0.25, r=0.1), 0.28), (0.07, tone("tri", note(64), 0.24, a=0.01, d=0.1, s=0.25, r=0.1), 0.28), (0.14, tone("sine", note(67), 0.30, a=0.01, d=0.1, s=0.22, r=0.16), 0.30)], 0.47, 0.62)
    sfx("sfx_error", [(0, tone("saw", 180, 0.14, s=0.6), 0.5), (0.16, tone("saw", 140, 0.2, s=0.6), 0.5)], 0.4)
    sfx("sfx_pop", [(0, sweep(300, 900, 0.09, "sine", 0.9, 12), 0.7)], 0.12)
    sfx("sfx_toast", [(0, tone("sine", 988, 0.09, a=0.002, s=0.4, r=0.05), 0.4), (0.09, tone("sine", 1319, 0.2, a=0.002, s=0.4, r=0.15), 0.4)], 0.32)
    sfx("sfx_message", [(0, tone("sine", 1046, 0.06, a=0.002, s=0.4, r=0.04), 0.4), (0.06, tone("sine", 1568, 0.1, a=0.002, s=0.4, r=0.08), 0.35)], 0.2)
    sfx("sfx_step", [(0, noise_burst(0.07, 0.8, 38, 0.35), 0.5), (0, sweep(140, 70, 0.06, "sine", 0.5, 20), 0.4)], 0.09, 0.5)
    sfx("sfx_knock", [(0, sweep(220, 120, 0.09, "sine", 1.0, 26), 0.9), (0.14, sweep(220, 120, 0.09, "sine", 1.0, 26), 0.8), (0.28, sweep(220, 120, 0.09, "sine", 1.0, 26), 0.8)], 0.42)
    sfx("sfx_door", [(0, noise_burst(0.2, 0.5, 10, 0.12), 0.5), (0, sweep(110, 60, 0.18, "sine", 1.0, 12), 0.8), (0.16, sweep(420, 300, 0.1, "square", 0.3, 20), 0.25)], 0.36)
    sfx("sfx_attack", [(0, noise_burst(0.25, 0.9, 12, 0.4), 0.7), (0.0, sweep(900, 200, 0.2, "saw", 0.6, 9), 0.4), (0.18, sweep(140, 50, 0.3, "sine", 1.0, 8), 0.9)], 0.55)
    sfx("sfx_gunshot", [(0, noise_burst(0.35, 1.0, 9), 0.9), (0, sweep(260, 40, 0.3, "sine", 1.0, 10), 0.9)], 0.5)
    sfx("sfx_heartbeat", [(0, sweep(70, 45, 0.16, "sine", 1.0, 14), 0.9), (0.24, sweep(62, 40, 0.18, "sine", 1.0, 12), 0.7)], 0.6)
    sfx("sfx_vote", [(0, tone("square", 784, 0.06, s=0.5), 0.4), (0.07, tone("square", 1047, 0.12, s=0.5, r=0.08), 0.4)], 0.3)
    sfx("sfx_tick", [(0, tone("sine", 1500, 0.025, a=0.001, d=0.01, s=0.3, r=0.01), 0.45)], 0.05)
    sfx("sfx_gavel", [(0, sweep(180, 60, 0.12, "sine", 1.0, 18), 1.0), (0, noise_burst(0.06, 0.6, 50, 0.3), 0.6)], 0.25)
    sfx("sfx_bell", [(0, tone("sine", note(79), 1.6, a=0.002, d=1.5, s=0.0, r=0.1), 0.6), (0, tone("sine", note(79) * 2.4, 1.2, a=0.002, d=1.1, s=0.0, r=0.1), 0.3), (0, tone("sine", note(79) * 3.9, 0.8, a=0.002, d=0.7, s=0.0, r=0.1), 0.15)], 1.8)
    sfx("sfx_night", [(0, tone("sine", note(40), 2.2, a=0.05, d=2.0, s=0.0, r=0.1), 0.8), (0, tone("sine", note(40) * 1.5, 1.8, a=0.05, d=1.7, s=0.0, r=0.1), 0.35), (0.0, sweep(220, 60, 1.6, "saw", 0.12, 1.4), 0.5)], 2.4)
    sfx("sfx_drop", [(0, sweep(500, 80, 0.4, "saw", 0.5, 6), 0.4), (0.38, sweep(110, 40, 0.3, "sine", 1.0, 9), 1.0), (0.38, noise_burst(0.2, 0.5, 18, 0.2), 0.5)], 0.8)
    sfx("sfx_ghost", [(0, sweep(300, 700, 0.8, "sine", 0.5, 2.0), 0.5), (0, sweep(310, 710, 0.8, "sine", 0.5, 2.0), 0.4)], 0.9, 0.5)
    sfx("sfx_reveal", [(0, sweep(100, 400, 0.5, "saw", 0.3, 2), 0.4), (0.5, tone("square", note(48), 0.5, s=0.7, r=0.3), 0.35), (0.5, tone("square", note(55), 0.5, s=0.7, r=0.3), 0.3), (0.5, tone("square", note(60), 0.5, s=0.7, r=0.3), 0.3), (0.5, noise_burst(0.4, 0.5, 8, 0.2), 0.3)], 1.2)
    sfx("sfx_whoosh", [(0, noise_burst(0.35, 0.7, 6, 0.08), 0.6)], 0.4, 0.5)
    sfx("sfx_win", [(i * 0.13, tone("square", note(n), 0.3, s=0.6, r=0.18), 0.35) for i, n in enumerate([60, 64, 67, 72, 76, 79, 84])] + [(0.9, tone("tri", note(72), 1.0, s=0.7, r=0.5), 0.4), (0.9, tone("tri", note(76), 1.0, s=0.7, r=0.5), 0.4), (0.9, tone("tri", note(79), 1.0, s=0.7, r=0.5), 0.4)], 2.1)
    sfx("sfx_lose", [(i * 0.28, tone("saw", note(n), 0.5, s=0.5, r=0.3), 0.3) for i, n in enumerate([67, 64, 60, 55])] + [(1.2, tone("saw", note(43), 1.2, s=0.6, r=0.8), 0.4)], 2.6)
    sfx("sfx_start", [(0, sweep(200, 1200, 0.5, "square", 0.3, 1.5), 0.4), (0.5, tone("square", note(72), 0.25, s=0.6), 0.4), (0.5, tone("square", note(79), 0.25, s=0.6), 0.4)], 1.0)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    make_sfx()
    menu_music()
    day_music()
    night_music()
    vote_music()


if __name__ == "__main__":
    main()
