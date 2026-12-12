#!/usr/bin/env python3
"""Valide un fichier JSON de ligue selon le format défini dans data/README.md."""

from __future__ import annotations

import json
import math
import re
import sys
from pathlib import Path
from typing import Any

RE_SNAKE_CASE = re.compile(r"^[a-z0-9]+(?:_[a-z0-9]+)*$")
RE_ABREV = re.compile(r"^[A-Z]{3}$")
RE_HEX_COULEUR = re.compile(r"^#[0-9A-Fa-f]{6}$")

POSTES_VALIDES = ("GB", "FIX", "ALA", "PIV")
COMPO_EQUIPE = {"GB": 2, "FIX": 2, "ALA": 2, "PIV": 2}
COMPO_TITULAIRES = {"GB": 1, "FIX": 1, "ALA": 2, "PIV": 1}
CLES_STATS = ("vitesse", "passe", "tir", "defense", "gardien")


def est_entier(valeur: Any) -> bool:
    """Vérifie que la valeur est un int strict (pas un bool)."""
    return isinstance(valeur, int) and not isinstance(valeur, bool)


def hex_vers_rgb(hex_str: str) -> tuple[int, int, int]:
    """Convertit '#RRGGBB' en triplet (R, G, B)."""
    return (
        int(hex_str[1:3], 16),
        int(hex_str[3:5], 16),
        int(hex_str[5:7], 16),
    )


def luminance_relative(rgb: tuple[int, int, int]) -> float:
    """Calcule la luminance relative WCAG d'une couleur RGB."""
    canaux: list[float] = []
    for c in rgb:
        s = c / 255.0
        canaux.append(s / 12.92 if s <= 0.03928 else ((s + 0.055) / 1.055) ** 2.4)
    return 0.2126 * canaux[0] + 0.7152 * canaux[1] + 0.0722 * canaux[2]


def ratio_contraste(hex_a: str, hex_b: str) -> float:
    """Calcule le ratio de contraste WCAG (1.0 à 21.0) entre deux couleurs."""
    la = luminance_relative(hex_vers_rgb(hex_a))
    lb = luminance_relative(hex_vers_rgb(hex_b))
    claire, sombre = max(la, lb), min(la, lb)
    return (claire + 0.05) / (sombre + 0.05)


def distance_rgb(hex_a: str, hex_b: str) -> float:
    """Calcule une distance euclidienne perceptuelle simple entre deux couleurs."""
    ra, ga, ba = hex_vers_rgb(hex_a)
    rb, gb, bb = hex_vers_rgb(hex_b)
    rmean = (ra + rb) / 2.0
    dr, dg, db = ra - rb, ga - gb, ba - bb
    return math.sqrt(
        (2 + rmean / 256.0) * dr * dr
        + 4 * dg * dg
        + (2 + (255.0 - rmean) / 256.0) * db * db
    )


def verifier_cles(
    obj: dict[str, Any],
    requises: set[str],
    contexte: str,
    erreurs: list[str],
) -> bool:
    """Vérifie la présence exacte des clés attendues dans un dictionnaire."""
    manquantes = sorted(requises - obj.keys())
    inconnues = sorted(obj.keys() - requises)
    ok = True
    if manquantes:
        erreurs.append(f"{contexte} : champs manquants : {', '.join(manquantes)}")
        ok = False
    if inconnues:
        erreurs.append(f"{contexte} : champs inconnus : {', '.join(inconnues)}")
        ok = False
    return ok


def moyenne_utile_joueur(joueur: dict[str, Any]) -> float:
    """Calcule la moyenne des stats utiles d'un joueur selon son poste."""
    stats = joueur["stats"]
    if joueur["poste"] == "GB":
        return float(stats["gardien"])
    return (
        stats["vitesse"] + stats["passe"] + stats["tir"] + stats["defense"]
    ) / 4.0


def valider_joueur(
    joueur: Any,
    idx_j: int,
    id_equipe: str,
    ids_joueurs_globaux: set[str],
    numeros_equipe: set[int],
    erreurs: list[str],
) -> None:
    """Valide un objet joueur et ses statistiques."""
    ctx = f"Équipe '{id_equipe}', joueur #{idx_j + 1}"
    if not isinstance(joueur, dict):
        erreurs.append(f"{ctx} : doit être un objet JSON.")
        return

    requises = {
        "id",
        "prenom",
        "nom",
        "numero",
        "poste",
        "age",
        "titulaire",
        "stats",
    }
    verifier_cles(joueur, requises, ctx, erreurs)

    j_id = joueur.get("id")
    if not isinstance(j_id, str) or not j_id:
        erreurs.append(f"{ctx} : 'id' doit être une chaîne non vide.")
    else:
        attendu = re.compile(rf"^{re.escape(id_equipe)}_\d{{2}}$")
        if not attendu.match(j_id):
            erreurs.append(
                f"{ctx} : 'id' ({j_id!r}) doit respecter '<id_equipe>_<2 chiffres>'."
            )
        if j_id in ids_joueurs_globaux:
            erreurs.append(f"{ctx} : 'id' dupliqué ({j_id!r}).")
        ids_joueurs_globaux.add(j_id)
        ctx = f"Joueur '{j_id}'"

    for champ in ("prenom", "nom"):
        val = joueur.get(champ)
        if not isinstance(val, str) or not val.strip():
            erreurs.append(f"{ctx} : '{champ}' doit être une chaîne non vide.")

    numero = joueur.get("numero")
    if not est_entier(numero) or not (1 <= numero <= 99):
        erreurs.append(f"{ctx} : 'numero' doit être un entier entre 1 et 99.")
    else:
        if numero in numeros_equipe:
            erreurs.append(
                f"{ctx} : 'numero' {numero} déjà utilisé dans l'équipe '{id_equipe}'."
            )
        numeros_equipe.add(numero)

    poste = joueur.get("poste")
    if poste not in POSTES_VALIDES:
        erreurs.append(
            f"{ctx} : 'poste' ({poste!r}) invalide, attendu parmi {POSTES_VALIDES}."
        )

    age = joueur.get("age")
    if not est_entier(age) or not (17 <= age <= 37):
        erreurs.append(f"{ctx} : 'age' doit être un entier entre 17 et 37.")

    titulaire = joueur.get("titulaire")
    if not isinstance(titulaire, bool):
        erreurs.append(f"{ctx} : 'titulaire' doit être un booléen.")

    stats = joueur.get("stats")
    if not isinstance(stats, dict):
        erreurs.append(f"{ctx} : 'stats' doit être un objet JSON.")
        return

    verifier_cles(stats, set(CLES_STATS), f"{ctx}.stats", erreurs)
    stats_valides = True
    for cle in CLES_STATS:
        val = stats.get(cle)
        if not est_entier(val) or not (1 <= val <= 99):
            erreurs.append(
                f"{ctx}.stats.{cle} : doit être un entier entre 1 et 99."
            )
            stats_valides = False
        elif val > 95:
            erreurs.append(
                f"{ctx}.stats.{cle} ({val}) : aucune stat ne doit dépasser 95."
            )

    if not stats_valides or poste not in POSTES_VALIDES:
        return

    if poste == "GB":
        if not (60 <= stats["gardien"] <= 90):
            erreurs.append(
                f"{ctx} (GB) : 'gardien' ({stats['gardien']}) doit être entre 60 et 90."
            )
        if not (15 <= stats["tir"] <= 45):
            erreurs.append(
                f"{ctx} (GB) : 'tir' ({stats['tir']}) doit être entre 15 et 45."
            )
        for cle in ("vitesse", "passe", "defense"):
            if not (30 <= stats[cle] <= 60):
                erreurs.append(
                    f"{ctx} (GB) : '{cle}' ({stats[cle]}) doit être entre 30 et 60."
                )
    else:
        if not (1 <= stats["gardien"] <= 25):
            erreurs.append(
                f"{ctx} ({poste}) : 'gardien' ({stats['gardien']}) doit être entre 1 et 25."
            )


def valider_equipe(
    equipe: Any,
    idx_e: int,
    ids_equipes: set[str],
    noms_equipes: set[str],
    abrevs_equipes: set[str],
    couleurs_principales: list[tuple[str, str]],
    ids_joueurs_globaux: set[str],
    erreurs: list[str],
) -> None:
    """Valide une équipe, ses couleurs et la composition de son effectif."""
    ctx = f"Équipe #{idx_e + 1}"
    if not isinstance(equipe, dict):
        erreurs.append(f"{ctx} : doit être un objet JSON.")
        return

    requises = {"id", "nom", "abreviation", "ville", "couleurs", "joueurs"}
    verifier_cles(equipe, requises, ctx, erreurs)

    e_id = equipe.get("id")
    if not isinstance(e_id, str) or not RE_SNAKE_CASE.match(e_id):
        erreurs.append(
            f"{ctx} : 'id' ({e_id!r}) doit être en snake_case (minuscules ASCII, chiffres, '_')."
        )
        e_id_str = f"equipe_{idx_e + 1}"
    else:
        if e_id in ids_equipes:
            erreurs.append(f"{ctx} : 'id' dupliqué ({e_id!r}).")
        ids_equipes.add(e_id)
        e_id_str = e_id
        ctx = f"Équipe '{e_id}'"

    nom = equipe.get("nom")
    if not isinstance(nom, str) or not nom.strip():
        erreurs.append(f"{ctx} : 'nom' doit être une chaîne non vide.")
    else:
        if nom in noms_equipes:
            erreurs.append(f"{ctx} : 'nom' dupliqué ({nom!r}).")
        noms_equipes.add(nom)

    abrev = equipe.get("abreviation")
    if not isinstance(abrev, str) or not RE_ABREV.match(abrev):
        erreurs.append(
            f"{ctx} : 'abreviation' ({abrev!r}) doit contenir exactement 3 lettres majuscules."
        )
    else:
        if abrev in abrevs_equipes:
            erreurs.append(f"{ctx} : 'abreviation' dupliquée ({abrev!r}).")
        abrevs_equipes.add(abrev)

    ville = equipe.get("ville")
    if not isinstance(ville, str) or not ville.strip():
        erreurs.append(f"{ctx} : 'ville' doit être une chaîne non vide.")

    couleurs = equipe.get("couleurs")
    if not isinstance(couleurs, dict):
        erreurs.append(f"{ctx} : 'couleurs' doit être un objet JSON.")
    else:
        verifier_cles(couleurs, {"principale", "secondaire"}, f"{ctx}.couleurs", erreurs)
        c_prin = couleurs.get("principale")
        c_sec = couleurs.get("secondaire")
        prin_ok = isinstance(c_prin, str) and bool(RE_HEX_COULEUR.match(c_prin))
        sec_ok = isinstance(c_sec, str) and bool(RE_HEX_COULEUR.match(c_sec))
        if not prin_ok:
            erreurs.append(
                f"{ctx}.couleurs.principale ({c_prin!r}) : format #RRGGBB attendu."
            )
        if not sec_ok:
            erreurs.append(
                f"{ctx}.couleurs.secondaire ({c_sec!r}) : format #RRGGBB attendu."
            )
        if prin_ok and sec_ok:
            contraste = ratio_contraste(c_prin, c_sec)
            if contraste < 3.0:
                erreurs.append(
                    f"{ctx}.couleurs : contraste insuffisant entre {c_prin} et {c_sec} "
                    f"(ratio {contraste:.2f} < 3.00)."
                )
            couleurs_principales.append((e_id_str, c_prin))

    joueurs = equipe.get("joueurs")
    if not isinstance(joueurs, list):
        erreurs.append(f"{ctx} : 'joueurs' doit être une liste.")
        return

    if len(joueurs) != 8:
        erreurs.append(
            f"{ctx} : doit contenir exactement 8 joueurs (trouvé {len(joueurs)})."
        )

    numeros_equipe: set[int] = set()
    compte_postes = {p: 0 for p in POSTES_VALIDES}
    compte_titulaires = {p: 0 for p in POSTES_VALIDES}
    total_titulaires = 0
    somme_titulaires = 0.0
    titulaires_valides = 0

    for idx_j, joueur in enumerate(joueurs):
        valider_joueur(
            joueur,
            idx_j,
            e_id_str,
            ids_joueurs_globaux,
            numeros_equipe,
            erreurs,
        )
        if isinstance(joueur, dict):
            poste = joueur.get("poste")
            titulaire = joueur.get("titulaire")
            if poste in compte_postes:
                compte_postes[poste] += 1
                if titulaire is True:
                    compte_titulaires[poste] += 1
            if titulaire is True:
                total_titulaires += 1
                stats = joueur.get("stats")
                if (
                    isinstance(stats, dict)
                    and poste in POSTES_VALIDES
                    and all(est_entier(stats.get(k)) for k in CLES_STATS)
                ):
                    somme_titulaires += moyenne_utile_joueur(joueur)
                    titulaires_valides += 1

    if compte_postes != COMPO_EQUIPE:
        erreurs.append(
            f"{ctx} : composition invalide {compte_postes}, attendu {COMPO_EQUIPE}."
        )
    if total_titulaires != 5:
        erreurs.append(
            f"{ctx} : exactement 5 titulaires attendus (trouvé {total_titulaires})."
        )
    if compte_titulaires != COMPO_TITULAIRES:
        erreurs.append(
            f"{ctx} : titulaires par poste invalides {compte_titulaires}, "
            f"attendu {COMPO_TITULAIRES}."
        )
    if titulaires_valides == 5:
        moy = somme_titulaires / 5.0
        if not (50.0 <= moy <= 85.0):
            erreurs.append(
                f"{ctx} : moyenne des stats utiles des titulaires ({moy:.1f}) "
                f"hors plage recommandée (~55 à ~80)."
            )


def valider_fichier(chemin: Path) -> list[str]:
    """Charge et valide un fichier JSON de ligue. Retourne la liste des erreurs."""
    erreurs: list[str] = []

    try:
        contenu = chemin.read_text(encoding="utf-8")
    except OSError as exc:
        return [f"Impossible de lire '{chemin}' : {exc}"]
    except UnicodeDecodeError as exc:
        return [f"Encodage UTF-8 invalide dans '{chemin}' : {exc}"]

    try:
        donnees = json.loads(contenu)
    except json.JSONDecodeError as exc:
        return [f"JSON invalide dans '{chemin}' : {exc}"]

    if not isinstance(donnees, dict):
        return ["La racine du fichier JSON doit être un objet."]

    requises_ligue = {"format_version", "id", "nom", "pays", "equipes"}
    verifier_cles(donnees, requises_ligue, "Ligue", erreurs)

    if donnees.get("format_version") != 1 or isinstance(
        donnees.get("format_version"), bool
    ):
        erreurs.append("Ligue : 'format_version' doit être l'entier 1.")

    ligue_id = donnees.get("id")
    if not isinstance(ligue_id, str) or not RE_SNAKE_CASE.match(ligue_id):
        erreurs.append(
            f"Ligue : 'id' ({ligue_id!r}) doit être en snake_case (minuscules ASCII, chiffres, '_')."
        )

    for champ in ("nom", "pays"):
        val = donnees.get(champ)
        if not isinstance(val, str) or not val.strip():
            erreurs.append(f"Ligue : '{champ}' doit être une chaîne non vide.")

    equipes = donnees.get("equipes")
    if not isinstance(equipes, list):
        erreurs.append("Ligue : 'equipes' doit être une liste.")
        return erreurs

    if len(equipes) != 8:
        erreurs.append(
            f"Ligue : 'equipes' doit contenir exactement 8 équipes (trouvé {len(equipes)})."
        )

    ids_equipes: set[str] = set()
    noms_equipes: set[str] = set()
    abrevs_equipes: set[str] = set()
    couleurs_principales: list[tuple[str, str]] = []
    ids_joueurs_globaux: set[str] = set()

    for idx_e, equipe in enumerate(equipes):
        valider_equipe(
            equipe,
            idx_e,
            ids_equipes,
            noms_equipes,
            abrevs_equipes,
            couleurs_principales,
            ids_joueurs_globaux,
            erreurs,
        )

    for i in range(len(couleurs_principales)):
        id_a, col_a = couleurs_principales[i]
        for j in range(i + 1, len(couleurs_principales)):
            id_b, col_b = couleurs_principales[j]
            dist = distance_rgb(col_a, col_b)
            if dist < 90.0:
                erreurs.append(
                    f"Couleurs principales trop proches entre '{id_a}' ({col_a}) "
                    f"et '{id_b}' ({col_b}) (distance {dist:.1f} < 90.0)."
                )

    return erreurs


def main(argv: list[str]) -> int:
    """Point d'entrée CLI."""
    if len(argv) != 2:
        print(f"Usage : {argv[0]} <chemin_ligue.json>", file=sys.stderr)
        return 1

    chemin = Path(argv[1])
    erreurs = valider_fichier(chemin)
    if erreurs:
        for err in erreurs:
            print(f"ERREUR : {err}")
        return 1

    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
