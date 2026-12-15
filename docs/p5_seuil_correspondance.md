# Palier 5 · Seuil et table de correspondance (tâche 3)

Pilote : Atou · 15 déc 2026 · Lambda `jaay-vision` (eu-west-1)

## Le principe en une image
Rekognition est un **témoin** qui dit ce qu'il voit, en anglais, avec une confiance en %.
La **table de correspondance** traduit chaque mot vers un rayon de Jaay, puis chaque mot **vote**
pour son rayon avec sa confiance. Le rayon qui a le plus de voix gagne. La fiche reste
**brouillon** : c'est la vendeuse qui valide.

## Le seuil d'étiquette : 70 %
- En dessous de 70 %, Rekognition « devine » : on ignore ces mots pour ne pas fausser le vote.
- Sur nos 11 photos, **toutes les étiquettes décisives étaient à 77 % ou plus**
  (Grain 77 %, Rose 81 %, Pepper 86 %, Cream 92 %…) : 70 % ne fait perdre aucune bonne réponse.
- Descendre plus bas ajouterait des mots peu sûrs, monter à 80 % ferait perdre « Grain 77 % ».

## Le seuil de modération : 60 %
Plus bas que l'étiquette, exprès : pour une image choquante, on préfère **signaler trop tôt**
(une personne vérifie) que publier par erreur sur la vitrine.

## Mots volontairement exclus
`Food`, `Wood`, `Bowl`, `Market`, `Table`, `Home Decor`, `Skin`, `Container` : ils apparaissent
sur presque toutes les photos et voteraient pour n'importe quel rayon.

## Ajustements de la tâche 3 (démarche itérative)
| Passage | Score | Constat | Correction |
|---|---|---|---|
| 1 | 5 / 11 affiché | 4 rayons justes comptés faux : la CLI Windows renvoyait `cosm�tiques` | Script de test : `PYTHONUTF8=1` + comparaison sur un morceau du mot sans accent |
| 1 | 9 / 11 réel | Bissap vu `Flower / Petal / Rose` : mots absents de la table | `Flower`, `Petal` → épices (au marché Tilène, la fleur vendue = bissap) |
| 1 | 9 / 11 réel | Poivre : `Produce 96 + Vegetable 86` battait `Pepper 86` | Mots « catégorie » (Fruit, Vegetable, Produce) comptent **pour moitié** ; `Pepper` → épices |
| 2 | **11 / 11** | Mangue et tomate restent en fruits et légumes, mur signalé | — |

## Limites honnêtes
- Table réglée **sur les mêmes photos** que le test : il faudra la vérifier sur de nouvelles photos
  (vraies photos des vendeuses).
- Un bouquet de fleurs fraîches irait en « épices » ; un piment frais (`Pepper`) aussi.
- Le wax est reconnu grâce à `Clothing` (la photo montre une femme qui le porte) : un wax plié
  serait plutôt vu `Textile / Pattern`, qui est aussi dans la table.
- Rekognition ne connaît pas les produits locaux (bissap, ditakh, thiouraye) : il voit des formes
  générales, d'où la validation par la vendeuse.
