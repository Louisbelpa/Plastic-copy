# Sillon : proposition de direction visuelle « Encre & Sillon »

Rédigé le 4 décembre 2026. Le code Swift n'a pas été modifié. Les maquettes se trouvent dans `design/` :

| Écran | Fichier |
|---|---|
| Aperçu de tous les écrans | [`00-apercu.png`](00-apercu.png) |
| Collection, grille | [`01-collection-grille.png`](01-collection-grille.png) |
| Collection, bac (remplace l'étagère) | [`02-collection-bac.png`](02-collection-bac.png) |
| Fiche disque | [`03-fiche-disque.png`](03-fiche-disque.png) |
| Fiche disque, mode sombre | [`03b-fiche-disque-sombre.png`](03b-fiche-disque-sombre.png) |
| Chercher | [`04-chercher.png`](04-chercher.png) |
| Lecture d'une photo | [`05-lecture-photo.png`](05-lecture-photo.png) |
| Envies | [`06-envies.png`](06-envies.png) |
| Listes | [`07-listes.png`](07-listes.png) |
| Réglages | [`08-reglages.png`](08-reglages.png) |
| Bienvenue (onboarding) | [`09-bienvenue.png`](09-bienvenue.png) |

Source modifiable : [`maquettes.html`](maquettes.html). Le fichier est autonome : pochettes fictives en CSS, icônes en SVG inline, aucune ressource réseau. Pour le rendu sous Linux, des polices de substitution remplacent celles de l'iPhone : Caladea pour New York, Inter pour SF Pro, JetBrains Mono pour SF Mono. Sur iPhone, ce sont bien les polices système qu'il faudra utiliser.

---

## 1. Constat sur l'existant

Voir les captures actuelles dans `captures/`. L'application fonctionne, mais rien ne la distingue d'un écran *Réglages* d'iOS :

- **Tout est en `List` / `Form` groupé** : en-têtes de section en petites capitales grises, `LabeledContent`, chevrons. La fiche disque ressemble à une fiche de contact.
- **Aucune hiérarchie typographique propre** : seules les tailles système en SF Pro sont utilisées, et le titre d'un album pèse visuellement autant que « Prix le plus bas ».
- **La couleur ne raconte rien.** L'orange d'accent est posé sur des boutons système, avec un vert `.green` et un rose `.pink` par défaut à côté. Il y a donc trois couleurs d'accent sans logique entre elles.
- **Les pochettes, seule vraie richesse visuelle, restent petites** et ne colorent rien autour d'elles.
- **Les fonctions fortes sont cachées.** Filtres, tri et vue tiennent dans un seul menu `…`. La valeur de la collection est une ligne de texte. Le tirage au hasard est un bouton de barre d'outils.
- **L'étagère 3D** (coverflow horizontal) est la seule touche de matière. Ce motif est très associé à l'ancien iTunes et à de nombreuses applications.

---

## 2. Recherche

### 2.1 Plastic : vinyle, CD, Discogs (référence principale)

Sources : [fiche App Store](https://apps.apple.com/fr/app/plastic-vinyle-cd-discogs/id6758337443) et [myplastic.app](https://myplastic.app). J'ai téléchargé et regardé les 7 captures d'écran App Store (images mzstatic, copiées dans le scratchpad de la session, pas dans le dépôt).

Ce que j'ai vu :

- **Base très neutre** (blanc cassé / gris très clair, texte noir, captures promotionnelles sur fond noir) **et un seul accent chaud** : un orange vermillon, visible notamment sur une étiquette de disque et dans les petites valeurs.
- **Typographie** : une grotesque neutre en gros titres, avec beaucoup de **chasse fixe (monospace) en capitales** pour les métadonnées (« 59 YEARS THIS WEEK », « 1967 », « JAZZ », « TAP TO SCAN », « SCANNED RECENTLY »). Ce mélange donne un côté « fiche technique / matériel audio ».
- **Fiche album** : grande pochette avec le disque qui dépasse sur le côté, dans une couleur qui rappelle la pochette. En dessous, des pastilles en monospace, des onglets en capsules (Album / Version / Notes), une liste de titres avec boutons de lecture et des confettis pour l'anniversaire de l'album.
- **Scan** : une interface en forme de **platine** (gros plateau gris « TAP TO SCAN », bras de lecture), puis les disques récemment scannés présentés en **disques ronds**.
- **Statistiques en grosses bulles blanches** (valeur totale, nombre scannés, envies) avec la variation en couleur d'accent.
- **Pages publiques / « mur »** de pochettes, et des collections en cartes montrant plusieurs pochettes.
- Site : promesse « Your Vinyl & CD shelf in a pocket », « The joy of flipping through your collection ». L'application a reçu un Red Dot. Modèle freemium (20 disques et 5 scans gratuits, puis Pro).

**Pourquoi c'est attrayant :** une **seule idée de matière forte** (l'objet disque : platine, disques ronds, disque qui sort de la pochette), une palette très retenue qui laisse les pochettes porter la couleur, une typographie à deux voix (grotesque et mono), des micro-moments d'émotion (anniversaires, confettis) et des chiffres mis en scène plutôt que listés.

**Ce que Sillon ne doit pas reprendre :** le noir et blanc avec accent orange (d'autant que l'orange actuel de Sillon, `#E8572A`, en est déjà très proche), les métadonnées en monospace et en capitales partout, la platine comme écran de scan, le disque qui sort de la pochette sur la fiche, les bulles de statistiques, les disques ronds pour les récents. Sillon retient seulement les **principes** : une matière signature, une palette retenue, des chiffres mis en scène, des moments d'émotion.

### 2.2 Discogs (application officielle)

Source : [App Store, id1036449551](https://apps.apple.com/fr/app/discogs/id1036449551). 6 captures regardées.

- **Ce qui marche** : l'encart « Estimated Collection Value » avec bas / médian / haut. Les en-têtes alphabétiques dans la wantlist. Le prix « From 83,00 $ » en pastille jaune sur chaque envie, qui se lit immédiatement. Un champ de recherche avec le bouton code-barres collé à côté. Un mode « shake » pour redécouvrir un disque au hasard.
- **Ce qui ne marche pas** : une interface noir et blanc très « catalogue », des rangées de liste denses, et une valeur affichée comme trois nombres sans représentation graphique. Le marketing en trame et halftone est fort, mais l'application elle-même reste plate.

### 2.3 CLZ Music

Source : [App Store, id317997093](https://apps.apple.com/fr/app/clz-music-cd-vinyl-database/id317997093). 6 captures regardées.

- **Ce qui marche** : la grille dense (3 colonnes) avec titre, artiste et année, efficace pour les grosses collections. La recherche par code-barres, artiste/titre ou n° de catalogue se fait au même endroit. L'édition des détails personnels est très complète (emplacement, état, prix d'achat).
- **Ce qui ne marche pas** : une barre de navigation bleu sarcelle saturée, l'apparence d'un formulaire de base de données et des onglets d'édition microscopiques. C'est exactement le reproche fait à Sillon : un outil fonctionnel sans aucune émotion.

### 2.4 Albums (lecteur centré sur les albums, Apple Music)

Source : [App Store, id1469948986](https://apps.apple.com/us/app/albums-music-library-player/id1469948986). 6 captures regardées.

- **Ce qui marche** : des **collections intelligentes en pastilles colorées** en haut de la grille (« Today in History », « Released Last 3 Months »…). Des sections éditoriales « Heavy Hitters » / « Diamonds in the Rough » avec mosaïques de pochettes. Des rapports d'écoute en chiffres. Un mini-lecteur flottant.
- **Ce qui ne marche pas** : un fond sombre uniforme et une multiplication de petites pastilles de couleurs vives sans lien avec les pochettes. C'est un peu chargé.

### 2.5 Vinylo

Source : [App Store, id6768346985](https://apps.apple.com/us/app/-/id6768346985). 5 captures regardées.

- **Ce qui marche** : une **vraie ambiance** (sombre, brun et or, serif élégante pour les titres), un journal d'écoute et une courbe de valeur de la collection. C'est la preuve qu'une serif fonctionne très bien pour un univers « disque ».
- **Ce qui ne marche pas** : l'application est très sombre et peu lisible (contrastes faibles, petits textes dorés sur brun). Les visuels promotionnels sont générés et ne montrent pas de vraies pochettes. On ne voit guère d'usage diurne ou en magasin.

### 2.6 Wax (Vinyl Record Collection)

Source : [App Store, id6760012383](https://apps.apple.com/us/app/id6760012383). 5 captures regardées.

- **Ce qui marche** : des pochettes de remplacement dessinées (initiale dans des sillons). Une liste d'envies avec priorités (« Holy grail », « Someday ») et prix maximum. Une étiquette « état » (VG+, NM) sur chaque disque. Des titres en grotesque très serrée.
- **Ce qui ne marche pas** : encore une palette sombre ambre et or, très proche de Vinylo. Le genre « nuit et doré » est en train de devenir le cliché de la catégorie.

### 2.7 Dribbble, recherche « vinyl collection app »

Source : [dribbble.com/search/vinyl-collection-app](https://dribbble.com/search/vinyl-collection-app), page rendue par navigateur headless. **Je n'ai vu que les vignettes de la page de résultats**, pas le détail des projets.

- « Spin Notes », concept : noir et rouge, gros disque, chiffres façon afficheur LCD. Effet affiche fort, mais peu applicable à une collection de 500 disques.
- « Crate Diggers » : noir et vert néon, photos de bacs. Identité forte, mais agressive.
- Concept de BAHUR78 : fond clair, disques qui sortent de leurs pochettes en liste verticale.
- Concept de Michael Flarup (collection de jeux) : étagère en bois skeuomorphe très chaleureuse. C'est la preuve que la matière fait vendre l'idée de « collection ».

**Ce qu'on en retient :** les concepts qui marquent ont tous **une métaphore physique** (bac, étagère, platine) et **une palette à deux ou trois couleurs**.

### 2.8 Non consulté

- **Behance** : la recherche renvoie une erreur 403, donc rien n'a été consulté.
- **Waxlog, Vinyl Shelf, Recordbox, MusicBuddy** : introuvables par la recherche web utilisée, rien de vu. (MusicBuddy n'apparaît que comme source d'import dans iCollect.)
- **iCollect Music** : fiche trouvée, mais aucune capture extraite de la page.
- **Spotify et Apple Music** : non consultés pendant cette recherche. Aucune analyse n'en est donnée pour ne pas parler de mémoire.
- **Dribbble** : vignettes seulement.

---

## 3. Direction artistique

### Concept en une phrase

> **« Le carnet d'un disquaire : du papier, de l'encre, des sillons, et les pochettes comme seules couleurs vives. »**

Sillon s'appuie sur une matière : le **papier imprimé d'une pochette et d'un bac de disquaire**, pas sur l'objet platine. On y retrouve une serif d'édition, des filets fins, des étiquettes de prix et des intercalaires alphabétiques. Ce sont des souvenirs de magasin plus que de matériel hi-fi.

### Deux options étudiées

**Option A, « Encre & Sillon » (recommandée).** Fond papier chaud, encre presque noire, **bleu de pressage** comme accent et **jaune d'étiquette** pour tout ce qui touche au prix. Serif New York pour les titres. Mode sombre « vinyle » brun-noir.
- Pour : se démarque à la fois des apps noir et blanc (Discogs, Plastic) et des apps nuit et doré (Vinylo, Wax). Reste lisible en plein jour chez un disquaire. Le jaune donne un code fonctionnel clair (jaune = argent).
- Contre : demande de la rigueur pour que le crème ne paraisse pas « sale ». On garde donc des surfaces de carte presque blanches.

**Option B, « Nuit de pressage ».** Sombre par défaut, couleur d'accent extraite de chaque pochette, typographie grotesque serrée.
- Pour : immersif, les pochettes ressortent.
- Contre : c'est précisément le registre de Vinylo et de Wax. On y perd en lisibilité et en identité propre, puisque l'accent varie tout le temps.

**Recommandation : option A**, avec une concession à B. La couleur dominante de la pochette est utilisée **uniquement dans l'en-tête de la fiche disque** (halo), là où elle a du sens.

### Éléments signature (originaux)

1. **Le ticket catalogue.** Le n° de catalogue s'affiche dans une petite étiquette jaune pâle en SF Mono, avec un œillet rond, comme une étiquette de prix de disquaire. C'est le seul usage de la monospace, réservé aux codes (n° de catalogue, matrice, code-barres).
2. **Le motif sillons.** Des cercles concentriques très fins, à 9 % d'opacité, dessinés en `Canvas`, en filigrane du compteur, des tuiles de recherche et de l'en-tête de fiche.
3. **Le bac à intercalaires.** La vue « étagère » devient un bac qu'on feuillette **verticalement**, avec des intercalaires lettrés bleus et un index A–Z.
4. **La jauge de valeur.** La valeur basse / médiane / haute devient une barre jaune avec un curseur, plutôt que trois nombres.

---

## 4. Système visuel

### 4.1 Palette

À déclarer dans `Assets.xcassets` en *Color Sets* avec les variantes Any et Dark. Les noms sont donnés à titre indicatif.

| Rôle | Nom | Clair | Sombre |
|---|---|---|---|
| Fond | `Papier` | `#F5F1EA` | `#121110` |
| Surface de carte | `Carte` | `#FFFDF9` | `#1C1A18` |
| Surface creuse (champ, pastille) | `Creux` | `#ECE6DB` | `#26231F` |
| Filet / séparateur | `Filet` | `#E2DACB` | `#34302A` |
| Texte principal | `Encre` | `#1A1814` | `#F2EDE4` |
| Texte secondaire | `Encre2` | `#6E675C` | `#A59D90` |
| Texte tertiaire | `Encre3` | `#A39A8C` | `#6F685E` |
| **Accent** (liens, onglet actif, CTA) | `BleuPressage` | `#2B44C4` | `#8C9BFF` |
| Accent appuyé | — | `#22379E` | `#7182F5` |
| Teinte d'accent (fond) | — | `#E3E7FA` | `#23284A` |
| **Prix / valeur** | `JauneEtiquette` | `#F0B93A` | `#F5C451` |
| Texte sur jaune | — | `#3A2A00` | `#2B1F00` |
| Teinte de jaune (ticket) | — | `#FBF0D3` | `#3A3020` |
| Possédé (rare : état de synchro) | `Possede` | `#2F7D57` | `#5BBE8B` |
| Envie / destructif | `Cire` | `#C8414B` | `#FF6B75` |

Règles :
- **Bleu** pour ce qui est **actionnable**, **jaune** pour ce qui est **argent**, **encre** pour l'état « possédé » (le bouton « Dans ma collection » est plein, couleur encre, et non vert).
- Pas plus d'un aplat de bleu par écran, hors tuiles de recherche.
- Contraste : bleu `#2B44C4` sur `#F5F1EA` ≈ 6,9:1, encre sur papier ≈ 15:1. Le jaune ne porte jamais de texte blanc, uniquement `#3A2A00`.

### 4.2 Typographie (polices système, aucun fichier à embarquer)

| Usage | Police | SwiftUI | Taille / graisse |
|---|---|---|---|
| Grand titre d'onglet | New York | `.font(.system(.largeTitle, design: .serif, weight: .bold))` | 34 pt Bold |
| Titre de disque (fiche) | New York | `.system(size: 30, weight: .bold, design: .serif)` | 30 pt Bold, `tracking(-0.4)` |
| Titre de disque (bac) | New York | `.system(.title, design: .serif, weight: .semibold)` | 26–28 pt Semibold |
| Titre de section | New York | `.system(.title3, design: .serif, weight: .semibold)` | 20–21 pt Semibold |
| Nom de liste | New York | `.system(.headline, design: .serif, weight: .bold)` | 17–18 pt |
| Corps, rangées | SF Pro | `.body` / `.subheadline` | 17 / 15 pt Regular |
| Titre sous pochette (grille) | SF Pro | `.footnote.weight(.semibold)` | 13 pt |
| Chiffres (prix, compteurs, stats) | SF Pro Rounded | `.system(size: 34, weight: .bold, design: .rounded).monospacedDigit()` | 34 / 19 pt Bold |
| Badges de format (LP, CD, 7") | SF Pro Rounded | `.system(size: 10, weight: .bold, design: .rounded)` | 10 pt |
| N° de catalogue, matrice, code-barres | SF Mono | `.system(.footnote, design: .monospaced, weight: .medium)` | 13 pt (22 pt dans « Lecture photo ») |

- Le **grand titre de navigation en serif** passe par `UINavigationBar.appearance().largeTitleTextAttributes`, avec une `UIFont` obtenue par `UIFontDescriptor.withDesign(.serif)` : `navigationTitle` n'accepte pas de police. Alternative : titre personnalisé dans le contenu et `.toolbar(.hidden)` sur la barre.
- Pas de capitales en en-tête de section : on écrit « Marché », pas « MARCHÉ DISCOGS ».
- Tout doit suivre Dynamic Type (styles relatifs ou `@ScaledMetric` pour les tailles fixes).

### 4.3 Iconographie (SF Symbols)

| Fonction | Symbole |
|---|---|
| Onglet Collection | `record.circle` (sélectionné : `record.circle.fill`) |
| Onglet Envies | `heart` / `heart.fill` |
| Onglet Chercher | `magnifyingglass` |
| Onglet Listes | `list.bullet.rectangle` |
| Onglet Réglages | `gearshape` |
| Piocher au hasard | `dice` (avec `.symbolEffect(.bounce)` au tap) |
| Trier | `arrow.up.arrow.down` |
| Filtrer | `slider.horizontal.3` |
| Vue grille / liste | `square.grid.2x2.fill` / `list.bullet` |
| Vue bac | `tray.full.fill` (ou symbole personnalisé « bac » exporté depuis l'app SF Symbols) |
| Scanner un code-barres | `barcode.viewfinder` |
| Lire une photo | `text.viewfinder` |
| Possédé | `checkmark` |
| Partager / exporter | `square.and.arrow.up` |
| Plus d'actions | `ellipsis` |
| Offres | `bag` |
| Note communauté | `star.fill` (jaune) |
| Ont / veulent | `person.2` / `heart` |
| Historique | `clock.arrow.circlepath` |
| Astuce | `lightbulb` |
| Synchroniser | `arrow.triangle.2.circlepath` |
| Devise | `eurosign` |
| Token | `lock` |
| Lien externe | `arrow.up.right.square` |

Rendu : `.symbolRenderingMode(.hierarchical)` dans les cartes, `.monochrome` dans les barres. Graisse `.medium` dans les boutons ronds de 36 pt.

### 4.4 Formes, ombres, matières

- **Rayons** (`RoundedRectangle(cornerRadius:style: .continuous)`) : pochette 4 pt (grille) / 6 pt (fiche) ; pastille 16 pt (capsule) ; champ 12 pt ; bouton 14 pt ; carte 20 pt ; tuile 22 pt ; feuille 14 pt.
- **Ombres**, uniquement sous les pochettes et les cartes :
  - pochette : `.shadow(color: .black.opacity(0.10), radius: 1, y: 1)` plus `.shadow(color: .black.opacity(0.35), radius: 10, y: 6)` ;
  - carte : `.shadow(color: Color("Encre").opacity(0.12), radius: 16, y: 8)` ;
  - pochette de fiche : ombre teintée de la couleur dominante (`radius: 30, y: 24`).
- **Lustre de pochette** : un `LinearGradient` blanc à 18 % → 0 en diagonale sur chaque pochette (overlay), pour l'effet carton plastifié.
- **Sillons** : `Canvas` qui trace des cercles concentriques tous les 6 pt, trait de 1 pt, opacité 0,09.
- **Pas de verre dépoli partout** : `.ultraThinMaterial` est réservé aux boutons posés sur le halo de la fiche et à la barre d'onglets.

---

## 5. Écran par écran

### 5.1 Collection, grille ([`01`](01-collection-grille.png))

Ce qui change :
- **Grand titre en serif**, boutons ronds de 36 pt (dé à gauche, tri et filtres à droite).
- **Carte compteur** : « 248 disques » en New York 44 pt, répartition par format, **jauge de valeur** jaune (bas / médian / haut) avec motif sillons en filigrane.
- **Filtres sortis du menu** : sélecteur de vue (grille / liste / bac) suivi de pastilles de format et de genre avec effectifs, dans un `ScrollView(.horizontal)`.
- Pochettes plus grandes (3 colonnes `GridItem(.flexible())`), **badge de format** (LP, 2LP, 7", CD) en surimpression, titre en semibold et artiste en secondaire.
- **Bouton flottant « Piocher »** couleur encre, en bas à droite.

Interactions et animations (iOS 17) :
- Changement de filtre : `withAnimation(.snappy)` et transitions `.opacity.combined(with: .scale(0.95))` sur les cellules.
- Compteur et valeur : `.contentTransition(.numericText(value:))` pendant la synchro.
- **Pincer pour changer la densité** (2 / 3 / 4 colonnes) avec `MagnifyGesture` et `@AppStorage`.
- Apparition au défilement : `.scrollTransition(.animated) { $0.opacity($1.isIdentity ? 1 : 0.6).scaleEffect($1.isIdentity ? 1 : 0.96) }`.
- **Piocher** : `symbolEffect(.bounce)` sur le dé, retour haptique `.sensoryFeedback(.impact(weight: .medium), trigger:)`, puis passage par une carte de résultat (`phaseAnimator` qui fait défiler 6 pochettes avant de s'arrêter) avant d'ouvrir la fiche.
- Menu contextuel sur une pochette (`.contextMenu` avec aperçu) : ajouter à une liste, ouvrir sur Discogs, partager.

### 5.2 Collection, liste

Non maquettée. Rangées sur fond `Carte` en `List(.plain)` sans séparateurs système. Pochette 56 pt, titre / artiste, puis une ligne `Encre3` avec année et format, et le **ticket catalogue** à droite. Pour le tri par artiste : index A–Z sur le bord (`ScrollViewReader` et `scrollTo`).

### 5.3 Collection, bac ([`02`](02-collection-bac.png))

Remplace le coverflow horizontal par un **bac qu'on feuillette verticalement** :
- La pochette courante est debout, légèrement inclinée vers l'avant. Celles de derrière sont basculées (`rotation3DEffect` autour de l'axe X) et on ne voit que leur tranche haute.
- Le **rebord avant du bac**, avec sa poignée, masque le bas de la pochette.
- **Intercalaire lettré** bleu quand la lettre (ou l'année, selon le tri) change. **Index A–Z** à droite pour sauter.
- Sous le bac : titre en serif, artiste, pastilles et ticket, puis les boutons « Piocher » et « Ouvrir la fiche ».

Réalisation en SwiftUI :
- `ScrollView(.vertical)` avec `LazyVStack(spacing: -200)` (pochettes qui se chevauchent), `.scrollTargetBehavior(.viewAligned)`, `.scrollPosition(id:)`.
- `.scrollTransition(.interactive, axis: .vertical) { content, phase in content.rotation3DEffect(.degrees(phase.value < 0 ? -55 * phase.value : 0), axis: (1,0,0), anchor: .bottom, perspective: 0.6).brightness(-0.08 * abs(phase.value)) }`.
- Retour haptique `.sensoryFeedback(.selection, trigger: centeredID)` à chaque disque, plus marqué au passage d'un intercalaire.
- Rebord du bac : simple `RoundedRectangle` en overlay, placé au-dessus du `ScrollView` dans un `ZStack`.

### 5.4 Fiche disque ([`03`](03-fiche-disque.png), [`03b`](03b-fiche-disque-sombre.png))

Ce qui change :
- On abandonne `List` au profit de `ScrollView` et de cartes.
- **Halo de la couleur dominante** de la pochette : dégradé vertical vers `Papier`, avec motif sillons blanc en filigrane. Les boutons de navigation sont en verre (`.ultraThinMaterial`).
- Pochette de 218 pt, **ombre teintée** de la couleur dominante.
- Titre en New York 30 pt Bold, **artiste en lien bleu** (vers une recherche par artiste), pastilles année / pays / format et ticket catalogue.
- Actions : **« Dans ma collection »** plein, couleur encre (et non vert système). **« Envie »** en contour, avec cœur rouge cire.
- **Carte Marché** : prix le plus bas en grand (SF Rounded 34 pt), « 37 en vente · Voir les offres », et une **échelle d'état** (M, NM, VG+, VG, G) en barres jaunes, l'état le plus courant étant mis en évidence. L'échelle remplace le `DisclosureGroup`.
- **Carte Communauté** : trois chiffres séparés par des filets.
- Plus bas (non maquetté) : *Titres* groupés par face (A / B) avec numéros en SF Mono, *Édition* (label et ticket, matrices en mono, codes-barres), *Ma note* (carte papier avec `TextEditor`), puis *Toutes les éditions* en carrousel horizontal de pochettes, et non en simple lien.

Couleur dominante :
- `CIFilter.areaAverage()` sur l'image réduite (rapide). Pour une couleur plus juste, `CIFilter.kMeans()` (k = 3, garder le cluster le plus saturé et non quasi-blanc).
- Mise en cache dans le modèle `Record` (champ `dominantHex`) pour éviter de recalculer.
- Ajuster la luminosité pour garantir un texte blanc lisible, puis atténuer en mode sombre.

Animations :
- **Transition pochette vers fiche** : `matchedGeometryEffect` si la grille et la fiche partagent un même conteneur (overlay maison). Avec `NavigationStack`, la transition zoom native (`.navigationTransition(.zoom(sourceID:in:))` et `.matchedTransitionSource`) demande **iOS 18**. On peut l'activer sous `if #available(iOS 18, *)` et garder un fondu en iOS 17.
- Effet de parallaxe sur la pochette : `.visualEffect { content, proxy in content.offset(y: -proxy.frame(in: .scrollView).minY * 0.3) }`, et un léger agrandissement quand on tire vers le bas.
- Ajout à la collection : le bouton se remplit avec `.contentTransition(.symbolEffect(.replace))` (`plus` → `checkmark`), retour haptique `.success`, et petit « tampon » encre (`keyframeAnimator` sur l'échelle).

### 5.5 Chercher ([`04`](04-chercher.png))

- Deux **grandes tuiles** côte à côte : **Scanner un code-barres** (bleu) et **Lire une photo** (jaune), titres en serif, sillons en filigrane, illustration en symbole 60 pt.
- **Astuce** sous forme de carte, avec exemple en ticket (« PCS 7027 »).
- **Trouvés récemment** : carrousel de pochettes avec l'origine (« scan », « photo ») et l'ancienneté. Nécessite de stocker l'historique (SwiftData, quelques lignes).
- **Recherches** : historique avec `clock.arrow.circlepath`.
- Pendant la saisie, résultats en rangées avec ticket catalogue et badge « Dans ta collection » ou « Envie » si le disque est déjà connu.
- Animation : tap sur une tuile → `scaleEffect(0.97)` avec `.spring(duration: 0.25)`, puis présentation plein écran du scanner (`fullScreenCover`).

### 5.6 Lecture d'une photo ([`05`](05-lecture-photo.png))

- La **photo reste visible** en haut de la feuille, avec **les zones de texte détectées encadrées** directement sur l'image : jaune pour le texte lu, bleu pour le n° de catalogue. Vision fournit déjà `boundingBox` pour chaque `VNRecognizedTextObservation` : on le convertit en coordonnées de la vue.
- **Ligne de balayage** animée pendant l'analyse (`phaseAnimator` sur l'offset vertical, puis disparition à la fin).
- **N° de catalogue détecté en grand ticket jaune** (SF Mono 22 pt), avec à côté le nombre d'éditions correspondantes.
- **Texte lu** en pastilles : sélectionnées en encre avec coche, codes en mono, texte peu probable en grisé. Taper une pastille l'ajoute à la requête dans l'ordre de sélection (`.animation(.snappy, value: selection)`).
- Champ de requête modifiable, puis bouton plein bleu « Chercher sur Discogs ».
- Retour haptique `.sensoryFeedback(.success, trigger: catno)` quand un n° est trouvé.

### 5.7 Envies ([`06`](06-envies.png))

- Le **prix devient l'information principale** : pastille jaune « dès 14 € » et nombre d'offres à droite de chaque carte. « — » grisé quand il n'y a aucune offre.
- Sous-titre de synthèse : « 34 disques · **12 en vente** · dès 9 € ».
- Pastilles : *Tout*, *En vente*, *Moins de 20 €*, format.
- **Point bleu** sur les envies dont le prix ou le nombre d'offres a changé depuis la dernière synchro (comparer avec la valeur précédente stockée).
- Tri par prix croissant proposé par défaut.
- Balayage : à gauche, « Je l'ai trouvé ! » (passe en collection, avec confettis discrets en `Canvas` ou `keyframeAnimator`) ; à droite, retirer.

### 5.8 Listes ([`07`](07-listes.png))

- Grille 2 colonnes de **cartes avec 3 pochettes en éventail** (rotations −9°, 0°, +9°), nom en New York Bold et nombre de disques.
- Carte « Nouvelle liste » en pointillés pleine largeur, bouton `+` rond bleu dans la barre.
- Détail d'une liste : en-tête teinté par la couleur dominante de la première pochette, réorganisation par glisser (`.onMove`).
- Animation : à l'ouverture, l'éventail se referme et devient la grille (`matchedGeometryEffect` sur les trois pochettes, dans le même écran avec un état `expanded`).

### 5.9 Réglages ([`08`](08-reglages.png))

- **Carte profil** : avatar (initiale en serif sur bleu), nom d'utilisateur Discogs, **état de synchro** en vert (« Synchronisé il y a 4 min ») et bouton de synchro rond avec `symbolEffect(.rotate)` pendant la synchro. `.rotate` demande iOS 18 ; en iOS 17, utiliser `rotationEffect` animé en boucle.
- **« Ton bac en chiffres »** : barres horizontales des genres avec **Swift Charts** (`BarMark`, couleur accent dégradée en opacité). La valeur basse / médiane / haute reprend la jauge de la grille.
- Groupes de réglages en cartes avec icônes carrées colorées : devise, exports CSV, profil Discogs.
- « Se déconnecter » seul dans sa carte, en rouge cire. Mentions légales en `Encre3`.

### 5.10 Bienvenue ([`09`](09-bienvenue.png))

- **Disque qui tourne lentement** (étiquette bleue « Sillon »), animé par `rotationEffect` avec `.linear(duration: 8).repeatForever(autoreverses: false)`. Il accélère légèrement quand on touche « Se connecter ».
- Accroche en New York 34 pt : « Ta discothèque, sillon par sillon. »
- **3 étapes numérotées** dans une carte, avec lien « Ouvrir » vers la page Développeurs de Discogs.
- Champ du token sur fond `Carte` avec cadenas, puis bouton plein bleu.
- Après connexion : écran de synchro avec les pochettes qui « tombent » dans le bac (`keyframeAnimator`) et le compteur qui monte (`numericText`).

### Transversal

- **Barre d'onglets** : `TabView` standard, `.tint(Color("BleuPressage"))`, fond `Papier` translucide (`.toolbarBackground(.visible, for: .tabBar)` et `.toolbarBackground(Color("Papier").opacity(0.86), for: .tabBar)`).
- **États vides** : `ContentUnavailableView` avec illustration sillons et texte en serif.
- **Pochette absente** : remplacer le disque noir générique par une pochette « papier » avec les **initiales de l'artiste en New York** sur une couleur dérivée du hash du titre.
- **Icône d'app** : un disque bleu de pressage vu de trois quarts sur fond papier, avec un unique sillon jaune. À dessiner (non maquetté).

---

## 6. Priorisation

### Quick wins (de quelques heures à 2 jours, aucun changement d'architecture)

1. **Palette dans `Assets`** (Papier, Carte, Encre, BleuPressage, JauneEtiquette) et `AccentColor` en bleu. Fond `Papier` sur toutes les vues (`.scrollContentBackground(.hidden)` et `.background(Color("Papier"))` sur les `List` / `Form`).
2. **Serif sur les titres** : grand titre de navigation (appearance), titre de la fiche, titres de section.
3. **Ticket catalogue** : un composant `CatalogTicket(text:)` réutilisé partout (fiche, liste, lecture photo, envies).
4. **Bouton « Dans ma collection » couleur encre** au lieu du vert, cœur rouge cire au lieu du rose système.
5. **Badges de format** sur les pochettes de la grille, et lustre sur les pochettes.
6. **Prix en pastille jaune** dans Envies.
7. **Chiffres en SF Rounded** avec `.monospacedDigit()` et `.contentTransition(.numericText())`.
8. **Retours haptiques** (`sensoryFeedback`) : piocher, ajouter, n° détecté.

### Chantiers moyens (de 2 à 5 jours chacun)

9. **Fiche disque en cartes** (`ScrollView`), avec carte Marché et échelle d'état, carte Communauté, titres par face.
10. **Couleur dominante** (Core Image, cache dans `Record`) et halo d'en-tête.
11. **Carte compteur et jauge de valeur**, puis filtres en pastilles visibles dans Collection et Envies.
12. **Chercher** : tuiles et historique « trouvés récemment » (petit modèle SwiftData).
13. **Lecture photo** : encadrés Vision sur l'image et ligne de balayage.
14. **Listes en éventail.**

### Chantiers lourds (une semaine ou plus)

15. **Vue bac** verticale avec intercalaires, index A–Z et retours haptiques, en remplacement de `ShelfView`.
16. **Transitions partagées** pochette → fiche (`matchedGeometryEffect` maison en iOS 17, zoom natif sous `#available(iOS 18, *)`).
17. **Envies « vivantes »** : détection des changements de prix entre deux synchros, point de nouveauté, balayage « Je l'ai trouvé ».
18. **Onboarding animé** et écran de première synchro.
19. **Icône d'app** et éléments de communication (captures App Store dans la même direction).

---

## 7. Sources consultées

- Plastic, App Store : https://apps.apple.com/fr/app/plastic-vinyle-cd-discogs/id6758337443 (7 captures regardées)
- Plastic, site : https://myplastic.app (texte et structure lus, images non affichées)
- Discogs, App Store : https://apps.apple.com/fr/app/discogs/id1036449551 (6 captures)
- CLZ Music, App Store : https://apps.apple.com/fr/app/clz-music-cd-vinyl-database/id317997093 (6 captures)
- Albums, App Store : https://apps.apple.com/us/app/albums-music-library-player/id1469948986 (6 captures)
- Vinylo, App Store : https://apps.apple.com/us/app/-/id6768346985 (5 captures)
- Wax, App Store : https://apps.apple.com/us/app/id6760012383 (5 captures)
- Dribbble, recherche « vinyl collection app » : https://dribbble.com/search/vinyl-collection-app (vignettes seulement)
- Behance, recherche « vinyl collection app » : https://www.behance.net/search/projects/vinyl%20collection%20app (refusé, HTTP 403)
- iCollect Music, App Store : https://apps.apple.com/us/app/-/id476622260 (fiche trouvée, captures non extraites)
