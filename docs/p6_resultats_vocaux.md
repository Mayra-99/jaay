# Palier 6 · Transcribe : 10 vocaux, avec et sans vocabulaire

Test du 15/12/2026, région eu-west-1, langue `fr-FR`, Lambda `jaay-ecoute`.
Chaque vocal est déposé comme une vendeuse (`entrees/<série>-NN/vocal.m4a`) ; la fiche
`<série>-NN` est lue dans `jaay-produits` et comparée à `donnees_test/vocaux/attendu.csv`.
Script : `deploiement/palier6_test_vocaux.ps1 -Serie avec` puis `-Serie sans`
(la série « sans » est lancée avec la variable `VOCABULAIRE` vide, puis le carnet est remis).

## Résultat

| | Avec le carnet `jaay-marche-fr` | Sans carnet |
|---|---|---|
| **Prix + unité justes** (objectif 8/10) | **8 / 10** ✅ | 8 / 10 |
| Produit juste | **7 / 10** | 4 / 10 |

## Détail

| N° | Phrase dite | Entendu AVEC carnet | Produit | Prix | Unité | Entendu SANS carnet | Produit | Prix + unité |
|---|---|---|---|---|---|---|---|---|
| 01 | Bissap séché de Tilène, mille cinq cents francs le kilo | Bisssap séché de Tilel 1 500 francs le kilo | bissap ✅ | 1500 | kilo | Bisab séché de Tel 1 500 francs le kilo | bisab séché ❌ | ✅ / ✅ |
| 02 | Mangues de Casamance, mille francs le kilo | Mangue de Casas, 1 000 francs le kilo | mangue ✅ | 1000 | kilo | (identique) | mangue ✅ | ✅ / ✅ |
| 03 | Ditakh bien frais, deux mille francs le kilo | Du tar bien frais, 2 000 francs le kilo | ❌ | 2000 | kilo | (identique) | ❌ | ✅ / ✅ |
| 04 | Madd de Ziguinchor, cinq cents francs le tas | madd de Giguinchor 500 francs le le tas | madd ✅ | 500 | tas | Mad de Ginchore 500 francs le le tas | madd ✅ | ✅ / ✅ |
| 05 | Bouye, le pain de singe, mille deux cents francs le kilo | Bye, le pain de singe, 1 200 francs le kilo | pain de singe ✅ | 1200 | kilo | Bouis, le pain de singe… | pain de singe ✅ | ✅ / ✅ |
| 06 | Thiouraye de la Médina, mille francs le sachet | Thouraï de la médina, 1 000 francs le sachet | thiouraye ✅ | 1000 | sachet | Trail de la médina… | trail ❌ | ✅ / ✅ |
| 07 | Thiakry au lait, sept cent cinquante francs le pot | Try au lait, 700 750 francs le pot | ❌ | 750 | pot | Jack au lait, 700 750… | ❌ | ✅ / ✅ |
| 08 | Pagne wax de Sandaga, six mille francs la pièce | Pinewax de Sandaga, 6 000 francs la pièce | pagne wax ✅ | 6000 | pièce | Pinew de Saga… | pinew ❌ | ✅ / ✅ |
| 09 | Beurre de karité de Colobane, deux mille francs le pot | beurre de karité de Colobane, 2 000 francs leeau | beurre de karité ✅ | 2000 | — | …de coloban… leeau | beurre de karité ✅ | ❌ / ❌ |
| 10 | Ditakh bu bees, kilo bi ñaari junni francs (wolof) | Des, Kobe, Noni, Frank | ❌ | — | — | Des, Kobe, Noni, Fran | ❌ | ❌ / ❌ |

## Ce qu'on en retient

- **Le carnet aide les noms, pas les nombres.** Avec le carnet, Transcribe écrit « Sandaga »,
  « Colobane », « madd » et se rapproche de « bissap », « thiouraye », « pagne wax » ; notre
  recherche du produit le plus ressemblant fait le reste (7/10 contre 4/10). Les prix et unités
  sont des mots français courants : Transcribe les entend aussi bien sans carnet (8/10 les deux fois).
- **Deux corrections de code (7d1728e)** : au 1er passage, la série « avec » faisait 7/10 car
  « 700 750 » (la vendeuse se reprend) donnait 700750 ; on garde maintenant le dernier nombre (750).
- **Raté 09** : « le pot » entendu « leeau ». La fiche reste en brouillon : la vendeuse complète
  l'unité au moment de valider (palier 7).
- **Raté 10 : le wolof.** Transcribe ne propose pas le wolof ; en `fr-FR`, une phrase wolof
  devient des mots français sans rapport. Limite honnête à dire à l'oral : pour les vendeuses
  qui parlent wolof, il faut soit un service qui reconnaît le wolof, soit la saisie à la main.
- Ditakh (« Du tar ») et thiakry (« Try », « Jack ») restent mal entendus même avec le carnet :
  piste suivante = ajouter d'autres prononciations dans `SoundsLike`, ou utiliser un modèle de
  langue personnalisé (payant en plus).
