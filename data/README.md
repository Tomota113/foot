# data/ — format des données de ligue

> Fichier écrit par Claude. agy produit les fichiers JSON qui respectent ce format,
> mais ne modifie pas ce README.

## Fichiers
- Un fichier par ligue : `data/ligue_<id>.json` (exemple : `data/ligue_kalinga.json`).
- Un fichier de ligue est **autonome** : il contient toutes ses équipes et tous ses joueurs.
  C'est ce fichier qu'on importera ou exportera plus tard.
- Encodage UTF-8, indentation 2 espaces. Les accents sont permis dans les textes,
  **pas** dans les `id`.

## Structure

```json
{
  "format_version": 1,
  "id": "kalinga",
  "nom": "Super Ligue du Kalinga",
  "pays": "Kalinga",
  "equipes": [
    {
      "id": "mbara_fc",
      "nom": "Mbara FC",
      "abreviation": "MBA",
      "ville": "Mbara",
      "couleurs": { "principale": "#1E5AA8", "secondaire": "#F2C230" },
      "joueurs": [
        {
          "id": "mbara_fc_01",
          "prenom": "Kofi",
          "nom": "Adewale",
          "numero": 1,
          "poste": "GB",
          "age": 27,
          "titulaire": true,
          "stats": { "vitesse": 52, "passe": 48, "tir": 30, "defense": 40, "gardien": 76 }
        }
      ]
    }
  ]
}
```

## Champs

### Ligue
| Champ | Type | Règle |
|---|---|---|
| `format_version` | entier | toujours `1` |
| `id` | texte | `snake_case`, minuscules ASCII, chiffres, `_` |
| `nom`, `pays` | texte | fictifs |
| `equipes` | liste | exactement **8** équipes |

### Équipe
| Champ | Type | Règle |
|---|---|---|
| `id` | texte | `snake_case`, unique dans la ligue |
| `nom` | texte | nom de club fictif, unique |
| `abreviation` | texte | **3 lettres majuscules**, unique (affichée au score) |
| `ville` | texte | ville fictive |
| `couleurs.principale` | texte | `#RRGGBB` (maillot) |
| `couleurs.secondaire` | texte | `#RRGGBB` (short) ; bien contrastée avec la principale |
| `joueurs` | liste | exactement **8** joueurs |

Les couleurs principales des 8 équipes doivent être assez différentes entre elles
(deux équipes doivent se distinguer sur le terrain).

### Joueur
| Champ | Type | Règle |
|---|---|---|
| `id` | texte | `<id_equipe>_<2 chiffres>`, unique |
| `prenom`, `nom` | texte | fictifs, jamais un vrai joueur |
| `numero` | entier | 1 à 99, unique dans l'équipe |
| `poste` | texte | `GB`, `FIX`, `ALA` ou `PIV` (voir plus bas) |
| `age` | entier | 17 à 37 |
| `titulaire` | booléen | exactement **5** titulaires par équipe |
| `stats` | objet | 5 entiers de **1 à 99** : `vitesse`, `passe`, `tir`, `defense`, `gardien` |

### Postes (futsal)
| Code | Poste | Rôle |
|---|---|---|
| `GB` | gardien de but | garde le but |
| `FIX` | fixo | défenseur central, dernier joueur de champ |
| `ALA` | ailier | côtés, défend et attaque |
| `PIV` | pivot | attaquant de pointe, dos au but |

Composition de chaque équipe (8 joueurs) :
- **2 GB, 2 FIX, 2 ALA, 2 PIV** ;
- les 5 titulaires : **1 GB, 1 FIX, 2 ALA, 1 PIV** (le losange 1-2-1 du jeu) ;
- remplaçants : 1 GB, 1 FIX, 1 PIV.

### Répartition des stats (pour que le jeu soit intéressant)
- `gardien` : 60 à 90 pour les GB ; **1 à 25** pour les joueurs de champ.
- Pour les GB : `tir` 15 à 45, les autres stats de champ 30 à 60.
- Profils typiques : FIX fort en `defense`, ALA fort en `vitesse`/`passe`, PIV fort en `tir`.
- Niveau des équipes varié : moyenne des stats « utiles » des titulaires entre ~55 (petite équipe)
  et ~80 (favori). Personne au-dessus de 95.
- Les titulaires sont en général meilleurs que les remplaçants de leur poste.

## Utilisation dans le jeu
Le jeu lit `stats` pour régler : vitesse de course (`vitesse`), précision et force des passes
(`passe`), puissance et précision des tirs (`tir`), portée et réussite des tacles (`defense`),
réflexes et plongeons du gardien (`gardien`). `couleurs` sert à colorer les maillots.
