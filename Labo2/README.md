# Flux : un langage où les valeurs coulent de gauche à droite

**Équipe :** Calvin Graf, Esteban Lopez

**Cours :** PLP, HEIG-VD, Projet 2

## Description

Flux est un petit langage où l'on enchaîne les calculs de gauche à droite, en faisant passer une valeur d'une fonction à l'autre avec `|`.

Dans la plupart des langages, on écrit `show(double(5))`. On lit donc le programme à l'envers : la dernière fonction appliquée est la première écrite. En Flux, on écrit `5 | double | show`, et le programme se lit dans l'ordre où il s'exécute : « prends 5, double-le, affiche le résultat ».

```
double [x] = x * 2
5 | double | show          # affiche 10
```

**Ce qui rend la syntaxe originale.**
- `|` fait passer une valeur à une fonction, à la place des appels imbriqués `f(g(x))`.
- `=>` range une valeur dans un nom : `20 => age`. La valeur va *dans* le nom, de gauche à droite, comme dans un pipeline.
- `[ ]` entoure toujours des paramètres ou des arguments, aussi bien pour une fonction (`add [a, b]`) que pour une boucle (`each [i]`).
- `? ... ! ...` exprime une condition sans `if` ni `else` : `n > 0 ? "positif" ! "négatif"`.
- La boucle est elle aussi un pipeline : `1..5 | each [i] { ... }` fait couler les nombres de 1 à 5 dans le bloc, un par un.

## Paradigme

Flux est un langage **fonctionnel** avec quelques éléments **impératifs**.

- **Fonctionnel :** on écrit des fonctions et on les enchaîne avec `|`. Les conditions et les blocs sont des expressions qui produisent une valeur, et la récursion est permise. Une fonction ne voit que ses arguments : `double [5]` vaut toujours `10`.
- **Impératif :** on peut changer la valeur d'une variable (`total + i => total`), répéter un bloc avec `each` et afficher avec `show`.

## Le langage en bref

### Valeurs et opérations

```
42                       # entier
"bonjour"                # texte
true                     # booléen

1 + 2 * 3                # 7
7 / 2                    # 3 (division entière)
7 % 2                    # 1 (reste)
"bon" + "jour"           # "bonjour"
x > 0 and not (y == 0)   # booléen
```

`and` et `or` n'évaluent leur partie droite que si c'est nécessaire : dans `false and x`, `x` n'est pas évalué.

### Variables

```
20 => age                # crée la variable age
age + 1 => age           # change sa valeur : age vaut 21
```

### Fonctions

```
double [x] = x * 2       # définition
add [a, b] = a + b
salut [] = "bonjour"     # fonction sans paramètre

add [2, 3]               # appel direct : 5
5 | double               # même chose que double [5] : 10
5 | add [1]              # même chose que add [5, 1] : 6
salut []                 # "bonjour"
```

Avec `|`, la valeur de gauche devient le **premier** argument de la fonction. Une fonction peut s'appeler elle-même (récursion), et elle peut être appelée avant l'endroit où elle est définie dans le fichier.

### Conditions

```
signe [n] = n > 0 ? "positif" ! "négatif ou nul"
```

`c ? a ! b` vaut `a` si `c` est vrai, sinon `b`. Seule la branche choisie est évaluée.

### Boucle

```
1..5 | each [i] {
  i | show               # affiche 1, 2, 3, 4, 5
}
```

`a..b` contient les entiers de `a` à `b`, les deux bornes comprises. Le bloc est exécuté une fois pour chaque entier, dans l'ordre croissant. Si `a` est plus grand que `b`, le bloc n'est jamais exécuté.

### Blocs

Un bloc `{ }` regroupe plusieurs instructions, une par ligne. Sa valeur est celle de sa dernière ligne :

```
moyenne [a, b] = {
  a + b => somme
  somme / 2              # valeur renvoyée
}
```

### Affichage

`show [v]` affiche `v` suivi d'un retour à la ligne. Les textes sont affichés sans guillemets.

### Règles de visibilité des noms

- Les fonctions se définissent uniquement au niveau principal du programme, jamais dans un bloc.
- Une fonction voit ses paramètres, ses propres variables et toutes les fonctions, mais **pas** les variables du programme principal.
- Dans un bloc, `expr => x` change la valeur de `x` si `x` existe déjà dans ce bloc ou autour. Sinon, `x` est créée et disparaît à la fin du bloc.
- Dans `each [i]`, `i` n'existe qu'à l'intérieur du bloc de la boucle.

## Syntaxe

### Éléments de base

| Élément | Règle |
|---|---|
| Entier (`ENTIER`) | Un ou plusieurs chiffres : `0`, `42`. `-7` s'écrit avec l'opérateur `-`. |
| Texte (`TEXTE`) | Entre guillemets doubles, sur une seule ligne. Échappements : `\"`, `\\`, `\n`. |
| Nom (`NOM`) | Une lettre ou `_`, suivie de lettres, de chiffres ou de `_` : `total`, `add_one`. |
| Mots réservés | `true`, `false`, `and`, `or`, `not`, `each`, et le nom `show` |
| Fin de ligne (`NL`) | Sépare les instructions. Une instruction tient sur une ligne, sauf à l'intérieur d'un bloc `{ }`. |
| Commentaire | De `#` jusqu'à la fin de la ligne. |

### Grammaire (EBNF)

**Comment lire la grammaire.** Chaque ligne est une règle : à gauche du `=` se trouve le nom de la règle, à droite ce qu'elle accepte.

| Notation | Signification |
|---|---|
| `a , b` | `a` puis `b` |
| `{ a }` | `a` répété 0, 1 ou plusieurs fois |
| `[ a ]` | `a` optionnel |
| `a \| b` | `a` ou `b` |
| `"or"` | texte écrit tel quel dans le code Flux |
| `EOF` | la fin du fichier |
| `(* ... *)` | commentaire |

Par exemple, `suite_ou = suite_et , { "or" , suite_et } ;` se lit : « une `suite_ou`, c'est une `suite_et`, puis, autant de fois qu'on veut, le mot `or` suivi d'une autre `suite_et` ». Elle accepte `a`, `a or b` et `a or b or c`.

Les règles d'expression vont de la moins prioritaire à la plus prioritaire. Chacune est construite à partir de la suivante, et c'est ce qui fixe la priorité des opérateurs.

```ebnf
(* Un programme : des instructions, une par ligne *)
programme        = { NL } , { instruction , NL , { NL } } , [ instruction ] , EOF ;

instruction      = def_fonction | instr_expression ;

(* double [x] = x * 2 *)
def_fonction     = NOM , "[" , [ parametres ] , "]" , "=" , expression ;
parametres       = NOM , { "," , NOM } ;                  (* a, b, c *)

(* 5 | double | show      ou      20 => age *)
instr_expression = expression , [ "=>" , NOM ] ;

expression       = flux ;

(* 5 | double | add [1] *)
flux             = condition , { "|" , cible } ;
cible            = "each" , "[" , NOM , "]" , bloc        (* each [i] { ... } *)
                 | NOM , [ "[" , [ arguments ] , "]" ] ;  (* double   ou   add [1] *)

(* n > 0 ? "positif" ! "négatif" *)
condition        = suite_ou , [ "?" , condition , "!" , condition ] ;

(* a or b or c *)
suite_ou         = suite_et , { "or" , suite_et } ;

(* a and b and c *)
suite_et         = negation , { "and" , negation } ;

(* not a *)
negation         = "not" , negation | comparaison ;

(* x > 0 *)
comparaison      = intervalle , [ op_comparaison , intervalle ] ;
op_comparaison   = "==" | "!=" | "<" | "<=" | ">" | ">=" ;

(* 1..5 *)
intervalle       = somme , [ ".." , somme ] ;

(* a + b - c *)
somme            = produit , { ( "+" | "-" ) , produit } ;

(* a * b / c *)
produit          = unaire , { ( "*" | "/" | "%" ) , unaire } ;

(* -x *)
unaire           = "-" , unaire | valeur ;

valeur           = ENTIER                                 (* 42 *)
                 | TEXTE                                  (* "bonjour" *)
                 | "true"
                 | "false"
                 | NOM , [ "[" , [ arguments ] , "]" ]    (* x   ou   add [2, 3] *)
                 | "(" , expression , ")"                 (* (1 + 2) *)
                 | bloc ;
arguments        = expression , { "," , expression } ;    (* 2, 3 *)

(* { des instructions, une par ligne } *)
bloc             = "{" , { NL } , { instruction , NL , { NL } } , [ instruction ] , "}" ;
```

### Priorité des opérateurs

Ce tableau résume la grammaire, de l'opérateur le moins prioritaire au plus prioritaire.

| Opérateurs | Exemple | Se lit |
|---|---|---|
| `\|` | `x * 2 \| show` | `(x * 2) \| show` |
| `? !` | `a ? 1 ! b ? 2 ! 3` | `a ? 1 ! (b ? 2 ! 3)` |
| `or` | `a or b and c` | `a or (b and c)` |
| `and` | `not a and b` | `(not a) and b` |
| `not` | `not x == 1` | `not (x == 1)` |
| `==` `!=` `<` `<=` `>` `>=` | `1 + 2 == 3` | `(1 + 2) == 3` |
| `..` | `1..n + 1` | `1..(n + 1)` |
| `+` `-` | `1 + 2 * 3` | `1 + (2 * 3)` |
| `*` `/` `%` | `-2 * 3` | `(-2) * 3` |
| `-` (négation) | `-x` | |

Les comparaisons ne s'enchaînent pas : `a < b < c` est refusé.

## Typage

Flux est **typé dynamiquement** : le type des valeurs est vérifié pendant l'exécution. Le typage est **fort** : il n'y a aucune conversion automatique. `1 + "a"` est une erreur, et une condition doit être un booléen.

| Type | Exemples |
|---|---|
| Entier | `0`, `42`, `-7`. Pas de dépassement de capacité : la taille n'est limitée que par la mémoire. |
| Booléen | `true`, `false` |
| Texte | `"bonjour"` |
| Intervalle | `1..5` |
| Rien | valeur renvoyée par `show` et par une boucle |

Les fonctions ne sont pas des valeurs : on ne peut ni les ranger dans une variable ni les passer en argument.

| Opérateur | Accepte |
|---|---|
| `+` | deux entiers (somme) ou deux textes (concaténation) |
| `-` `*` `/` `%` | deux entiers. `/` et `%` arrondissent vers zéro : `-7 / 2` vaut `-3`. Diviser par zéro est une erreur. |
| `<` `<=` `>` `>=` | deux entiers |
| `==` `!=` | deux valeurs du même type |
| `and` `or` `not` | des booléens |

## Modèle d'exécution

Flux est **interprété**.

- `flux programme.flux` exécute un fichier.
- `flux` seul lance un **REPL** : on tape une instruction, elle est exécutée et son résultat est affiché. Les fonctions et les variables restent disponibles pour les lignes suivantes, et `:quit` quitte le REPL.

```
flux> double [x] = x * 2
flux> 5 | double
10
flux> 5 | doubel
Erreur (ligne 1) : la fonction 'doubel' n'existe pas.
flux> :quit
```

**Avant l'exécution**, tout le programme est vérifié. S'il contient une de ces erreurs, il n'est pas exécuté du tout :
- une erreur d'écriture (texte non fermé, caractère inconnu) ou de grammaire
- une variable utilisée avant d'être définie
- une fonction inconnue, ou appelée avec un mauvais nombre d'arguments (avec `|`, la valeur de gauche compte pour un argument)
- une fonction définie dans un bloc, deux fonctions avec le même nom, ou deux paramètres avec le même nom
- un nom de fonction utilisé comme variable, ou une redéfinition de `show`

**Pendant l'exécution**, les erreurs de type et la division par zéro arrêtent le programme.

Chaque erreur indique sa ligne.

## Exemple

Le fichier `exemple.flux` :

```
# Fonctions
double [x] = x * 2
add [a, b] = a + b
signe [n] = n > 0 ? "positif" ! "négatif ou nul"
fact [n] = n <= 1 ? 1 ! n * fact [n - 1]

# Pipelines
5 | double | show
3 | add [4] | show
-2 | signe | show

# Boucle et variable
0 => total
1..5 | each [i] {
  i | fact | show
  total + i => total
}
"Somme de 1 à 5 :" | show
total | show
```

Résultat de `flux exemple.flux` :

```
10
7
négatif ou nul
1
2
6
24
120
Somme de 1 à 5 :
15
```

### Exemples d'erreurs

| Programme | Message |
|---|---|
| `5 \| doubel \| show` | `Erreur (ligne 1) : la fonction 'doubel' n'existe pas.` |
| `add [1]` | `Erreur (ligne 1) : 'add' attend 2 arguments, mais en reçoit 1.` |
| `y + 1 \| show` | `Erreur (ligne 1) : la variable 'y' n'est pas définie.` |
| `5 + \| show` | `Erreur (ligne 1) : une valeur est attendue après '+'.` |
| `"bonjour \| show` | `Erreur (ligne 1) : texte non fermé.` |
| `1 + "a" \| show` | `Erreur (ligne 1) : '+' attend deux entiers ou deux textes, mais a reçu un entier et un texte.` |
| `10 / 0 \| show` | `Erreur (ligne 1) : division par zéro.` |
| `5 ? 1 ! 2` | `Erreur (ligne 1) : la condition doit être un booléen, mais a reçu un entier.` |
