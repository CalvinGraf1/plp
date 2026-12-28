module ParserSpec (tests) where

import AST
import Error (Error (..))
import Lexer (tokenize)
import Parser (parse)

tests :: [(String, Bool)]
tests =
    -- Instructions
    [ ("parser : programme vide", tree "" == Right [])
    , ("parser : lignes vides et commentaires seuls", tree "\n# rien\n\n" == Right [])
    , ("parser : définition",
        tree "double [x] = x * 2" ==
            Right [Define (Function 1 "double" ["x"] (Binary 1 (Var 1 "x") Mul (IntLit 2)))])
    , ("parser : définition sans paramètre",
        tree "salut [] = \"bonjour\"" == Right [Define (Function 1 "salut" [] (TextLit "bonjour"))])
    , ("parser : appel, qui commence comme une définition",
        tree "add [2, 3]" == Right [Evaluate (Call 1 "add" [IntLit 2, IntLit 3])])
    , ("parser : affectation", tree "20 => age" == Right [Assign 1 (IntLit 20) "age"])
    , ("parser : la dernière ligne peut finir sans fin de ligne", tree "1\n2" == tree "1\n2\n")

    -- "|" est du sucre syntaxique : la valeur de gauche devient le premier argument.
    , ("parser : 5 | double", "5 | double" `sameAs` "double [5]")
    , ("parser : 5 | add [1]", "5 | add [1]" `sameAs` "add [5, 1]")
    , ("parser : 5 | salut []", "5 | salut []" `sameAs` "salut [5]")
    , ("parser : pipeline de gauche à droite", "5 | f | g [1] | show" `sameAs` "show [g [f [5], 1]]")

    -- Le tableau des priorités du README : l'exemple doit donner le même arbre
    -- que la version avec parenthèses.
    , ("priorité : |", "x * 2 | show" `sameAs` "(x * 2) | show")
    , ("priorité : ? !", "a ? 1 ! b ? 2 ! 3" `sameAs` "a ? 1 ! (b ? 2 ! 3)")
    , ("priorité : or", "a or b and c" `sameAs` "a or (b and c)")
    , ("priorité : and", "not a and b" `sameAs` "(not a) and b")
    , ("priorité : not", "not x == 1" `sameAs` "not (x == 1)")
    , ("priorité : ==", "1 + 2 == 3" `sameAs` "(1 + 2) == 3")
    , ("priorité : ..", "1..n + 1" `sameAs` "1..(n + 1)")
    , ("priorité : + -", "1 + 2 * 3" `sameAs` "1 + (2 * 3)")
    , ("priorité : * / %", "-2 * 3" `sameAs` "(-2) * 3")
    -- sameAs ne suffit pas si les parenthèses étaient ignorées : elles changent l'arbre.
    , ("priorité : les parenthèses comptent", tree "(1 + 2) * 3" /= tree "1 + 2 * 3")

    , ("associativité : -", "a - b - c" `sameAs` "(a - b) - c")
    , ("associativité : / et *", "a / b * c" `sameAs` "(a / b) * c")
    , ("associativité : or", "a or b or c" `sameAs` "(a or b) or c")
    , ("condition dans la première branche", "a ? b ? 1 ! 2 ! 3" `sameAs` "a ? (b ? 1 ! 2) ! 3")
    , ("opérateurs préfixes répétés",
        tree "not not --x" ==
            Right [Evaluate (Unary 1 Not (Unary 1 Not (Unary 1 Negate (Unary 1 Negate (Var 1 "x")))))])
    , ("parser : tous les opérateurs binaires",
        map operator ["+", "-", "*", "/", "%", "==", "!=", "<", "<=", ">", ">=", "and", "or", ".."] ==
            map Just [ Add, Sub, Mul, Div, Mod, Equal, NotEqual, Less, LessEqual,
                       Greater, GreaterEqual, And, Or, Range ])

    -- Blocs et boucles : chaque noeud garde sa propre ligne.
    , ("parser : boucle",
        tree "1..5 | each [i] {\n  i | show\n  t + i => t\n}" ==
            Right [ Evaluate (Each 1 (Binary 1 (IntLit 1) Range (IntLit 5)) "i"
                        [ Evaluate (Call 2 "show" [Var 2 "i"]),
                          Assign 3 (Binary 3 (Var 3 "t") Add (Var 3 "i")) "t" ]) ])
    , ("parser : bloc comme valeur",
        tree "{\n\n  1 => x\n  x }" ==
            Right [Evaluate (Block [Assign 3 (IntLit 1) "x", Evaluate (Var 4 "x")])])
    , ("parser : bloc vide", tree "{ }" == Right [Evaluate (Block [])])
    , ("parser : un bloc peut continuer un pipeline",
        tree "{\n  5\n} | show" == Right [Evaluate (Call 3 "show" [Block [Evaluate (IntLit 5)]])])
    -- Permis par la grammaire : c'est l'analyse sémantique qui refuse ce programme.
    , ("parser : définition dans un bloc",
        tree "{ f [] = 1 }" == Right [Evaluate (Block [Define (Function 1 "f" [] (IntLit 1))])])

    -- Erreurs : le message et la ligne.
    , ("erreur : opérande manquant (exemple du README)",
        fails "5 + | show" 1 "une valeur est attendue après '+'.")
    , ("erreur : opérande manquant en fin de ligne",
        fails "1\n2 *\n3" 2 "une valeur est attendue après '*'.")
    , ("erreur : définition sans corps", fails "f [x] =" 1 "une valeur est attendue après '='.")
    , ("erreur : instruction qui commence mal",
        fails "* 2" 1 "une valeur est attendue à la place de '*'.")
    , ("erreur : not n'est pas permis après +",
        fails "5 + not x" 1 "une valeur est attendue à la place de 'not'.")
    , ("erreur : deux valeurs sur une ligne",
        fails "5 5" 1 "une fin de ligne est attendue à la place de '5'.")
    , ("erreur : comparaisons enchaînées", fails "a < b == c" 1 "'==' ne s'enchaîne pas avec '<'.")
    , ("erreur : intervalles enchaînés", fails "1..2..3" 1 "'..' ne s'enchaîne pas avec '..'.")
    , ("erreur : condition sans !", fails "a ? 1" 1 "'!' est attendu à la place de la fin du fichier.")
    , ("erreur : parenthèse non fermée",
        fails "(1 + 2\n" 1 "')' est attendu à la place de la fin de ligne.")
    , ("erreur : virgule oubliée", fails "add [1 2]" 1 "']' est attendu à la place de '2'.")
    , ("erreur : virgule en trop", fails "add [1, ]" 1 "une valeur est attendue à la place de ']'.")
    , ("erreur : crochet non fermé avant une définition",
        fails "add [1, 2\nf [x] = x" 1 "']' est attendu à la place de la fin de ligne.")
    , ("erreur : bloc non fermé",
        fails "f [x] = {\n  x\n" 3 "'}' est attendu à la place de la fin du fichier.")
    , ("erreur : accolade en trop", fails "1\n}" 2 "une valeur est attendue à la place de '}'.")
    , ("erreur : pipeline vers une valeur",
        fails "5 | 3" 1 "un nom de fonction est attendu après '|'.")
    , ("erreur : each sans variable",
        fails "1..5 | each { }" 1 "'[' est attendu à la place de '{'.")
    , ("erreur : each sans bloc",
        fails "1..5 | each [i] show" 1 "'{' est attendu à la place de 'show'.")
    , ("erreur : mot réservé comme variable",
        fails "20 => true" 1 "un nom est attendu à la place de 'true'.")
    , ("erreur : paramètre qui n'est pas un nom",
        fails "f [1] = 2" 1 "un nom est attendu à la place de '1'.")
    ]
  where
    tree source = tokenize source >>= parse

    -- Les deux programmes sont corrects et donnent le même arbre.
    sameAs source expected = either (const False) (const True) (tree source) && tree source == tree expected

    fails source line message = tree source == Left (Error line message)

    -- Le noeud que donne un opérateur entre deux variables.
    operator symbol = case tree ("a " ++ symbol ++ " b") of
        Right [Evaluate (Binary 1 (Var 1 "a") op (Var 1 "b"))] -> Just op
        _                                                      -> Nothing
