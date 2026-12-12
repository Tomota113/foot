#!/usr/bin/env python3
"""Génère les bruitages rétro 8/16-bit du jeu dans assets/sons/ (.wav mono 16 bits 22050 Hz).

Utilise uniquement la bibliothèque standard Python (wave, struct, math, random).
"""

import math
import os
import random
import struct
import wave

FREQUENCE = 22050
DOSSIER_SORTIE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sons")

CRETE_EFFET_DBFS = -3.0
CRETE_AMBIANCE_DBFS = -12.0


def _dbfs_vers_amplitude(dbfs: float) -> float:
    return 10.0 ** (dbfs / 20.0)


def _onde_carree(phase: float, rapport: float = 0.5) -> float:
    """Signal rectangulaire (-1 ou +1), phase en tours [0..1)."""
    return 1.0 if (phase % 1.0) < rapport else -1.0


def _passe_bas_1p(echantillons: list[float], coupure_hz: float, circulaire: bool = False) -> list[float]:
    """Filtre passe-bas du 1er ordre ; circulaire=True réchauffe le filtre pour boucler sans clic."""
    if not echantillons:
        return []
    rc = 1.0 / (2.0 * math.pi * max(coupure_hz, 1.0))
    dt = 1.0 / FREQUENCE
    alpha = dt / (rc + dt)
    y = 0.0
    if circulaire:
        echauf = min(len(echantillons), int(0.15 * FREQUENCE))
        for x in echantillons[-echauf:]:
            y += alpha * (x - y)
    sortie = []
    for x in echantillons:
        y += alpha * (x - y)
        sortie.append(y)
    return sortie


def _passe_haut_1p(echantillons: list[float], coupure_hz: float, circulaire: bool = False) -> list[float]:
    """Filtre passe-haut du 1er ordre."""
    bas = _passe_bas_1p(echantillons, coupure_hz, circulaire=circulaire)
    return [x - b for x, b in zip(echantillons, bas)]


def _passe_bande(echantillons: list[float], bas_hz: float, haut_hz: float, circulaire: bool = False) -> list[float]:
    return _passe_haut_1p(_passe_bas_1p(echantillons, haut_hz, circulaire=circulaire), bas_hz, circulaire=circulaire)


def _appliquer_fondus(echantillons: list[float], entree_ms: float, sortie_ms: float) -> list[float]:
    """Applique des fondus doux en entrée et en sortie pour éviter tout clic."""
    n = len(echantillons)
    out = list(echantillons)
    n_in = min(n, int(FREQUENCE * entree_ms / 1000.0))
    n_out = min(n, int(FREQUENCE * sortie_ms / 1000.0))
    for i in range(n_in):
        out[i] *= 0.5 * (1.0 - math.cos(math.pi * i / max(n_in, 1)))
    for i in range(n_out):
        idx = n - 1 - i
        out[idx] *= 0.5 * (1.0 - math.cos(math.pi * i / max(n_out, 1)))
    return out


def _normaliser_et_quantifier(echantillons: list[float], dbfs: float) -> list[int]:
    """Normalise la crête vers `dbfs` et convertit en entiers signés 16 bits."""
    pic = max((abs(x) for x in echantillons), default=0.0)
    cible = 32767.0 * _dbfs_vers_amplitude(dbfs)
    echelle = (cible / pic) if pic > 1e-9 else 0.0
    return [max(-32767, min(32767, int(round(x * echelle)))) for x in echantillons]


def _ecrire_wav(nom: str, echantillons: list[float], dbfs: float = CRETE_EFFET_DBFS) -> float:
    os.makedirs(DOSSIER_SORTIE, exist_ok=True)
    chemin = os.path.join(DOSSIER_SORTIE, nom)
    pcm = _normaliser_et_quantifier(echantillons, dbfs)
    with wave.open(chemin, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(FREQUENCE)
        wf.writeframes(struct.pack(f"<{len(pcm)}h", *pcm))
    return len(pcm) / FREQUENCE


def gen_passe() -> list[float]:
    """Petit « toc » de pied, sec (0,08 s)."""
    duree = 0.08
    n = int(round(duree * FREQUENCE))
    rng = random.Random(101)
    bruit = _passe_bande([rng.uniform(-1.0, 1.0) for _ in range(n)], 400.0, 2200.0)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / FREQUENCE
        freq = 105.0 + 230.0 * math.exp(-t * 52.0)
        phase += freq / FREQUENCE
        corps = math.sin(2.0 * math.pi * phase) * math.exp(-t * 48.0)
        clic = bruit[i] * math.exp(-t * 140.0) * 0.45
        out.append(corps + clic)
    return _appliquer_fondus(out, 2.0, 6.0)


def gen_tir() -> list[float]:
    """Frappe plus grave et plus forte (0,15 s)."""
    duree = 0.15
    n = int(round(duree * FREQUENCE))
    rng = random.Random(102)
    bruit = _passe_bande([rng.uniform(-1.0, 1.0) for _ in range(n)], 180.0, 1400.0)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / FREQUENCE
        freq = 52.0 + 165.0 * math.exp(-t * 30.0)
        phase += freq / FREQUENCE
        onde = math.sin(2.0 * math.pi * phase) + 0.35 * math.sin(4.0 * math.pi * phase)
        corps = math.tanh(1.6 * onde) * math.exp(-t * 21.0)
        impact = bruit[i] * math.exp(-t * 45.0) * 0.65
        out.append(corps + impact)
    return _appliquer_fondus(out, 2.0, 10.0)


def gen_rebond() -> list[float]:
    """Ballon contre la balustrade, bref et mat (0,06 s)."""
    duree = 0.06
    n = int(round(duree * FREQUENCE))
    rng = random.Random(103)
    bruit = _passe_bande([rng.uniform(-1.0, 1.0) for _ in range(n)], 220.0, 950.0)
    out = []
    p1 = 0.0
    p2 = 0.0
    for i in range(n):
        t = i / FREQUENCE
        p1 += (135.0 + 45.0 * math.exp(-t * 60.0)) / FREQUENCE
        p2 += 230.0 / FREQUENCE
        boing = (0.75 * math.sin(2.0 * math.pi * p1) + 0.25 * math.sin(2.0 * math.pi * p2)) * math.exp(-t * 62.0)
        mat = bruit[i] * math.exp(-t * 95.0) * 0.5
        out.append(boing + mat)
    return _appliquer_fondus(out, 2.0, 6.0)


def gen_arret() -> list[float]:
    """Ballon capté par le gardien, « pouf » étouffé (0,12 s)."""
    duree = 0.12
    n = int(round(duree * FREQUENCE))
    rng = random.Random(104)
    bruit = _passe_bas_1p([rng.uniform(-1.0, 1.0) for _ in range(n)], 520.0)
    bruit = _passe_haut_1p(bruit, 70.0)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / FREQUENCE
        freq = 65.0 + 55.0 * math.exp(-t * 32.0)
        phase += freq / FREQUENCE
        attaque = min(1.0, t / 0.008)
        env = attaque * math.exp(-t * 28.0)
        pouf = (bruit[i] * 1.4 + 0.45 * math.sin(2.0 * math.pi * phase)) * env
        out.append(pouf)
    return _appliquer_fondus(out, 4.0, 12.0)


def _gen_sifflet(duree: float, graine: int, fin_ms: float) -> list[float]:
    """Sifflet d'arbitre à bille (porteuse ~2850 Hz + trille ~35 Hz + souffle)."""
    n = int(round(duree * FREQUENCE))
    rng = random.Random(graine)
    souffle = _passe_bande([rng.uniform(-1.0, 1.0) for _ in range(n)], 2200.0, 3800.0)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / FREQUENCE
        trille = math.sin(2.0 * math.pi * 35.0 * t)
        freq = 2850.0 + 85.0 * trille
        phase += freq / FREQUENCE
        porteuse = math.sin(2.0 * math.pi * phase) + 0.15 * math.sin(4.0 * math.pi * phase)
        mod_amp = 0.82 + 0.18 * math.sin(2.0 * math.pi * 35.0 * t + 0.6)
        signal = (porteuse * mod_amp) + souffle[i] * 0.18
        out.append(signal)
    return _appliquer_fondus(out, 15.0, fin_ms)


def gen_sifflet_court() -> list[float]:
    return _gen_sifflet(0.40, 105, 35.0)


def gen_sifflet_long() -> list[float]:
    return _gen_sifflet(0.90, 106, 60.0)


def gen_but() -> list[float]:
    """Petit jingle joyeux montant : 4 notes carrées rétro (~1 s)."""
    notes = [
        (523.25, 0.14),  # Do5
        (659.25, 0.14),  # Mi5
        (783.99, 0.14),  # Sol5
        (1046.50, 0.58), # Do6 tenue
    ]
    out = []
    for idx, (freq, dur) in enumerate(notes):
        n = int(round(dur * FREQUENCE))
        phase = 0.0
        segment = []
        for i in range(n):
            t = i / FREQUENCE
            # Légère vibration sur la dernière note tenue pour le côté 16-bit.
            f = freq * (1.0 + (0.006 * math.sin(2.0 * math.pi * 6.5 * t) if idx == 3 and t > 0.1 else 0.0))
            phase += f / FREQUENCE
            onde = _onde_carree(phase, rapport=0.25)
            # Douce enveloppe percussive sur les 3 premières notes, tenue puis déclin sur la 4e.
            decay = math.exp(-t * (6.0 if idx < 3 else 2.2))
            segment.append(onde * decay)
        segment = _appliquer_fondus(segment, 3.0, 12.0 if idx < 3 else 45.0)
        out.extend(segment)
    return _appliquer_fondus(_passe_bas_1p(out, 5500.0), 1.0, 8.0)


def gen_foule_but() -> list[float]:
    """Clameur de foule : bruit filtré qui monte puis redescend (~2 s)."""
    duree = 2.0
    n = int(round(duree * FREQUENCE))
    rng = random.Random(108)
    brut = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    grave = _passe_bande(brut, 200.0, 850.0)
    aigu = _passe_bande(brut, 850.0, 2200.0)
    out = []
    for i in range(n):
        u = i / max(n - 1, 1)
        # Montée franche vers 0,25..0,45 puis redescente progressive.
        if u < 0.25:
            env = 0.25 + 0.75 * (0.5 * (1.0 - math.cos(math.pi * u / 0.25)))
        else:
            env = math.exp(-((u - 0.25) / 0.75) * 2.1)
        brillance = 0.35 + 0.65 * env
        voix = grave[i] * 1.1 + aigu[i] * brillance * 0.8
        # Légère ondulation de clameur.
        ondulation = 0.92 + 0.08 * math.sin(2.0 * math.pi * 5.5 * (i / FREQUENCE))
        out.append(voix * env * ondulation)
    return _appliquer_fondus(out, 20.0, 120.0)


def gen_foule_ambiance() -> list[float]:
    """Murmure de foule en boucle sans clic au raccord (~4 s, -12 dBFS)."""
    duree = 4.0
    n = int(round(duree * FREQUENCE))
    rng = random.Random(109)
    brut = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    # Filtrage circulaire : l'état de fin se raccorde exactement au début.
    murmure = _passe_bande(brut, 180.0, 820.0, circulaire=True)
    chaleur = _passe_bande(brut, 820.0, 1450.0, circulaire=True)
    out = []
    for i in range(n):
        # Nombre entier de périodes sur 4 s (1 cycle et 2 cycles) -> boucle parfaite.
        phase = 2.0 * math.pi * i / n
        respiration = 0.88 + 0.08 * math.sin(phase) + 0.04 * math.sin(2.0 * phase + 1.1)
        out.append((murmure[i] * 1.15 + chaleur[i] * 0.45) * respiration)
    return out


def gen_menu_deplacer() -> list[float]:
    """Bip court de déplacement dans le menu (0,05 s)."""
    duree = 0.05
    n = int(round(duree * FREQUENCE))
    out = []
    phase = 0.0
    for i in range(n):
        t = i / FREQUENCE
        phase += 660.0 / FREQUENCE
        onde = _onde_carree(phase, rapport=0.25)
        out.append(onde * math.exp(-t * 35.0))
    return _appliquer_fondus(_passe_bas_1p(out, 5000.0), 2.0, 8.0)


def gen_menu_valider() -> list[float]:
    """Bip de validation dans le menu (0,15 s)."""
    segments = [
        (880.0, 0.055),
        (1318.5, 0.095),
    ]
    out = []
    for idx, (freq, dur) in enumerate(segments):
        n = int(round(dur * FREQUENCE))
        phase = 0.0
        seg = []
        for i in range(n):
            t = i / FREQUENCE
            phase += freq / FREQUENCE
            seg.append(_onde_carree(phase, rapport=0.25) * math.exp(-t * (14.0 if idx == 0 else 18.0)))
        out.extend(_appliquer_fondus(seg, 2.0, 5.0 if idx == 0 else 15.0))
    return _appliquer_fondus(_passe_bas_1p(out, 5500.0), 1.0, 8.0)


SONS = [
    ("passe.wav", gen_passe, CRETE_EFFET_DBFS),
    ("tir.wav", gen_tir, CRETE_EFFET_DBFS),
    ("rebond.wav", gen_rebond, CRETE_EFFET_DBFS),
    ("arret.wav", gen_arret, CRETE_EFFET_DBFS),
    ("sifflet_court.wav", gen_sifflet_court, CRETE_EFFET_DBFS),
    ("sifflet_long.wav", gen_sifflet_long, CRETE_EFFET_DBFS),
    ("but.wav", gen_but, CRETE_EFFET_DBFS),
    ("foule_but.wav", gen_foule_but, CRETE_EFFET_DBFS),
    ("foule_ambiance.wav", gen_foule_ambiance, CRETE_AMBIANCE_DBFS),
    ("menu_deplacer.wav", gen_menu_deplacer, CRETE_EFFET_DBFS),
    ("menu_valider.wav", gen_menu_valider, CRETE_EFFET_DBFS),
]


def verifier_sons() -> None:
    """Relit chaque .wav avec wave et contrôle canaux, fréquence, 16 bits et niveau crête."""
    for nom, _, cible_dbfs in SONS:
        chemin = os.path.join(DOSSIER_SORTIE, nom)
        with wave.open(chemin, "rb") as wf:
            canaux = wf.getnchannels()
            largeur = wf.getsampwidth()
            freq = wf.getframerate()
            nb_frames = wf.getnframes()
            brut = wf.readframes(nb_frames)
        assert canaux == 1, f"{nom}: attendu 1 canal, lu {canaux}"
        assert largeur == 2, f"{nom}: attendu 2 octets (16 bits), lu {largeur}"
        assert freq == FREQUENCE, f"{nom}: attendu {FREQUENCE} Hz, lu {freq}"
        echantillons = struct.unpack(f"<{nb_frames}h", brut)
        pic = max(abs(x) for x in echantillons)
        pic_dbfs = 20.0 * math.log10(pic / 32767.0)
        duree = nb_frames / freq
        saut_raccord = abs(echantillons[0] - echantillons[-1])
        assert abs(pic_dbfs - cible_dbfs) < 0.1, f"{nom}: crête {pic_dbfs:.2f} != {cible_dbfs}"
        print(
            f"  OK {nom:<19} {duree:.3f} s  {freq} Hz  {canaux} ch  16 bits  "
            f"crête {pic_dbfs:+.2f} dBFS  raccord={saut_raccord}"
        )


def main() -> None:
    print(f"Génération de {len(SONS)} sons dans {DOSSIER_SORTIE}...")
    for nom, generateur, dbfs in SONS:
        echantillons = generateur()
        _ecrire_wav(nom, echantillons, dbfs)
    print("Vérification avec wave :")
    verifier_sons()


if __name__ == "__main__":
    main()
