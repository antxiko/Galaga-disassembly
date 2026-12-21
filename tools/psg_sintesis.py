#!/usr/bin/env python3
"""El sintetizador del AY-3-8910 (y del SCC) y el paso a MP3, sacados de la maquinaria de la serie.

Entra una lista de cuadros; cada cuadro, la lista de escrituras (registro, valor) al PSG en ese cuadro.
Sale el sonido a 44.100 Hz. No sabe nada del juego: las escrituras las da tools/sonidos.py ejecutando el
motor del cartucho.
"""

RELOJ_PSG = 1789772.5
MUESTREO = 44100
VOLUMEN = (0.0, 0.0137, 0.0205, 0.0291, 0.0423, 0.0618, 0.0847, 0.1369,
           0.1691, 0.2647, 0.3527, 0.4499, 0.5704, 0.6873, 0.8482, 1.0)


def sintetiza(cuadros, hz=60, psg0=None):
    import numpy as np
    regs = [0] * 16
    regs[7] = 0xB8          # el mezclador como lo deja el arranque del MSX
    for r, v in (psg0 or {}).items():
        regs[r] = v
    por_cuadro = MUESTREO / hz
    fase = [0.0, 0.0, 0.0]
    lfsr, ruido_fase, ruido_bit = 1, 0.0, 0
    env_fase = 0.0
    salida, acumulado = [], 0.0
    ondas = [[0] * 32 for _ in range(4)]       # el SCC: cuatro formas de onda
    scc_per, scc_vol, scc_on = [0] * 5, [0] * 5, 0
    scc_fase = [0.0] * 5
    for escr in cuadros:
        for r, v in escr:
            if r >= 0x100:
                o = r - 0x100
                if o < 0x80:
                    b = v - 256 if v > 127 else v
                    ondas[o >> 5][o & 31] = b
                elif o < 0x8A:
                    c = (o - 0x80) >> 1
                    if o & 1:
                        scc_per[c] = (scc_per[c] & 0xFF) | ((v & 0x0F) << 8)
                    else:
                        scc_per[c] = (scc_per[c] & 0xF00) | v
                elif o < 0x8F:
                    scc_vol[o - 0x8A] = v & 0x0F
                elif o == 0x8F:
                    scc_on = v
                continue
            regs[r & 15] = v
            if (r & 15) == 13:
                env_fase = 0.0
        acumulado += por_cuadro
        n = int(acumulado)
        acumulado -= n
        t = np.arange(n)
        mezcla = np.zeros(n)
        np_ = (regs[6] & 0x1F) or 1
        paso_r = RELOJ_PSG / (16 * np_) / MUESTREO
        pos = ruido_fase + paso_r * t
        cambios = int(pos[-1]) if n else 0
        bits = np.empty(cambios + 1, dtype=bool)
        bits[0] = ruido_bit
        for k in range(1, cambios + 1):
            nuevo = (lfsr ^ (lfsr >> 3)) & 1
            lfsr = (lfsr >> 1) | (nuevo << 16)
            bits[k] = lfsr & 1
        ruido = bits[pos.astype(int)]
        ruido_bit = bits[-1]
        ruido_fase = (ruido_fase + paso_r * n) - cambios
        ep = (regs[11] | (regs[12] << 8)) or 1
        paso_e = RELOJ_PSG / (256 * ep) / MUESTREO * 16
        epos = env_fase + paso_e * t
        forma = regs[13] & 0x0F
        idx = epos.astype(int)
        ciclo, dentro = idx // 16, idx % 16
        sube = (forma & 4) != 0
        if forma < 8:
            env = np.where(ciclo == 0, dentro if sube else 15 - dentro, 0)
        else:
            alterna, sostiene = (forma & 2) != 0, (forma & 1) != 0
            if sostiene:
                fin = (15 if sube else 0) ^ (15 if alterna else 0)
                env = np.where(ciclo == 0, dentro if sube else 15 - dentro, fin)
            else:
                dir_ = (ciclo % 2 == 1) if alterna else np.zeros(n, bool)
                env = np.where(dir_ ^ sube, dentro, 15 - dentro)
        env_fase += paso_e * n
        for c in range(3):
            tp = (regs[2 * c] | ((regs[2 * c + 1] & 0x0F) << 8)) or 1
            f = RELOJ_PSG / (16 * tp)
            tono_off = (regs[7] >> c) & 1
            ruido_off = (regs[7] >> (c + 3)) & 1
            if f >= MUESTREO / 2:
                tono = np.full(n, 0.5)
            else:
                ph = fase[c] + f / MUESTREO * t
                tono = ((ph % 1.0) < 0.5).astype(float)
            fase[c] = (fase[c] + f / MUESTREO * n) % 1.0
            puerta = np.maximum(tono, tono_off) * np.maximum(ruido, ruido_off)
            v = regs[8 + c]
            nivel = (np.array(VOLUMEN)[env.astype(int)] if v & 0x10
                     else VOLUMEN[v & 0x0F])
            mezcla += puerta * nivel
        for c in range(5):                        # el SCC: 5 canales de onda
            if not (scc_on >> c) & 1 or not scc_vol[c]:
                continue
            f = 3579545.0 / (32 * (scc_per[c] + 1))
            if f > 20000:
                continue
            onda_c = np.array(ondas[min(c, 3)], dtype=float) / 128.0
            ph = scc_fase[c] + f / MUESTREO * t
            mezcla += 0.45 * (scc_vol[c] / 15.0) * onda_c[(ph * 32).astype(int) % 32]
            scc_fase[c] = (scc_fase[c] + f / MUESTREO * n) % 1.0
        salida.append(mezcla)
    onda = np.concatenate(salida) if salida else np.zeros(0)
    if len(onda) > 2205:
        onda = onda - np.convolve(onda, np.ones(2205) / 2205, mode="same")
    pico = np.max(np.abs(onda)) or 1.0
    return (onda / pico * 0.9 * 32767).astype(np.int16)


def desarrolla(cuadros, vuelta, hz=60, fundido=8.0):
    if vuelta is None:
        return cuadros, 0
    k = int(fundido * hz)
    bucle = cuadros[vuelta:]
    cola = (bucle * (k // len(bucle) + 1))[:k]
    return cuadros + cola, k


def a_mp3(muestras, ruta, fundido_cuadros=0, hz=60):
    import lameenc
    import numpy as np
    m = muestras.astype(float)
    if fundido_cuadros:
        k = min(int(fundido_cuadros * MUESTREO / hz), len(m))
        m[-k:] *= np.linspace(1.0, 0.0, k)
    enc = lameenc.Encoder()
    enc.set_bit_rate(64)
    enc.set_in_sample_rate(MUESTREO)
    enc.set_channels(1)
    enc.set_quality(2)
    datos = enc.encode(m.astype(np.int16).tobytes()) + enc.flush()
    with open(ruta, "wb") as f:
        f.write(datos)


def sonido_mudo(cuadros):
    return not any(v & 0x1F for escr in cuadros for r, v in escr
                   if 8 <= r <= 10)
