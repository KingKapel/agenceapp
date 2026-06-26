# Formulaire Monitoring Branch

Source : [Formulaire_Monitoring Branch.xlsx](Formulaire_Monitoring%20Branch.xlsx), feuille `Evaluation Branch`.

## Colonnes retenues

- `Section` : regroupement fonctionnel du formulaire.
- `Item` : element a evaluer, stocke comme `CRITERE.libelle`.
- `Localisation` : emplacement de verification dans l'agence, stocke comme `CRITERE.localisation`.
- `Etat` : note saisie par l'evaluateur, stockee dans `NOTE.valeur` avec l'echelle `2=Bon`, `1=Moyen`, `0=Mauvais`.
- `Score` : score de l'item sur 2, derive de l'etat saisi.
- `Observation` : commentaire terrain, stocke dans `NOTE.commentaire`.

## Sections et volumes

- `VISIBILITE INTERNE` : 16 items.
- `VISIBILITE EXTERNE` : 5 items.
- `ETAT GENERAL` : 11 items.

Total : 32 items actifs dans le referentiel `CRITERE`.

## Localisation des agences

La table `AGENCE` doit stocker la localisation administrative et geographique : `province`, `ville`, `commune`, `quartier`, `adresse`, `latitude`, `longitude`.

## Calcul du score

Chaque item a `score_max = 2` et `poids_max = 1` par defaut. Le score total est calcule en pourcentage :

```text
score_total = (Σ((NOTE.valeur / CRITERE.score_max) × CRITERE.poids_max) / Σ(CRITERE.poids_max)) × 100
```