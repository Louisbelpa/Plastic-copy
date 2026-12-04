# Sillon

App iOS **gratuite** (SwiftUI) pour gérer sa collection de vinyles et de CD, synchronisée avec **Discogs**.
Pas d'abonnement, pas de limite de scans, pas de publicité.

## Fonctionnalités

- **Collection et envies (wantlist)** synchronisées dans les deux sens avec ton compte Discogs.
- **Scan de code-barres** (VisionKit) : trouve l'édition exacte et ouvre directement sa fiche quand il n'y a qu'un résultat.
- **Lecture de photo (OCR sur l'iPhone)** : photographie une pochette ou l'étiquette centrale, Sillon lit le texte et détecte le n° de catalogue (ex. « PCS 7027 », « 2C 064-04173 ») pour retrouver l'édition exacte. Gratuit, illimité, hors ligne (framework Vision d'Apple).
- **Recherche** par artiste, titre, n° de catalogue ou matrice.
- **Fiche disque** : pochette, titres, label et n° de catalogue, codes-barres et matrices, note de la communauté (l'ont / le veulent).
- **Prix du marché** : prix le plus bas en vente, nombre d'offres, estimation selon l'état*, valeur basse / médiane / haute de la collection.
- **Toutes les éditions** d'un album, avec filtre (pays, label, format…).
- **Trois vues** : grille, liste, étagère 3D (pochettes qui pivotent). Tri, filtres par format et par genre, tirage au hasard.
- **Listes personnelles** et **notes** sur chaque disque (stockées sur l'iPhone).
- **Export CSV** de la collection et des envies.

\* Les estimations selon l'état viennent de l'endpoint `price_suggestions` de Discogs, qui exige d'avoir rempli ses paramètres vendeur sur Discogs. Sinon, cette ligne n'apparaît pas.

## Lancer le projet

Prérequis : Mac avec **Xcode 16 ou plus récent**, iPhone sous **iOS 17+**.

1. Ouvre `Sillon.xcodeproj`.
2. Cible *Sillon* › *Signing & Capabilities* : choisis ton équipe (un compte Apple gratuit suffit pour installer sur ton iPhone) et, si besoin, change le Bundle Identifier (`com.example.sillon`).
3. Lance sur ton iPhone. Le scan de code-barres ne fonctionne pas dans le simulateur : utilise la saisie manuelle.
4. Au premier lancement, colle ton **token personnel Discogs** : [discogs.com/settings/developers](https://www.discogs.com/settings/developers) › *Generate new token*.

Le projet utilise des dossiers synchronisés (Xcode 16) : tout fichier ajouté dans `Sillon/` est compilé automatiquement.
Si le projet ne s'ouvre pas, régénère-le avec XcodeGen : `brew install xcodegen && xcodegen` (voir `project.yml`).

## Structure

```
Sillon/
├── App/SillonApp.swift          Point d'entrée, onglets
├── Models/                      SwiftData : Record, RecordList, routes de navigation
├── Discogs/                     Client API, modèles JSON, trousseau (token)
├── Services/                    Synchronisation, export CSV, lecture de texte (OCR)
└── Views/
    ├── Library/                 Collection / envies (grille, liste, étagère)
    ├── Detail/                  Fiche disque, éditions
    ├── Search/                  Recherche, scanner de code-barres
    ├── Lists/                   Listes personnelles
    ├── Settings/                Connexion, réglages
    └── Components/              Pochette, lignes, partage
```

## Limites connues

- L'API Discogs autorise 60 requêtes/minute : la première synchro d'une grosse collection prend quelques secondes (100 disques par requête).
- Un disque possédé en plusieurs exemplaires n'apparaît qu'une fois.
- Les notes et listes ne sont pas envoyées sur Discogs.
- La lecture de photo s'appuie sur le texte : une pochette sans aucun texte ne sera pas reconnue (prends alors l'étiquette ou le dos). Le texte courbé des étiquettes est parfois mal lu.

Sillon n'est pas affilié à Discogs. Données fournies par l'API Discogs.
