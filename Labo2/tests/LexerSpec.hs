module LexerSpec (tests) where

import Error (Error (..))
import Lexer (tokenize)
import Token (Token (..), TokenKind (..))

tests :: [(String, Bool)]
tests =
    -- Le lexer garde la ligne de chaque token et termine toujours par TEOF.
    [ ("lexer : programme vide", tokenize "" == Right [Token 1 TEOF])
    , ("lexer : la ligne avance à chaque fin de ligne",
        tokenize "5\n\nx" == Right [ Token 1 (TInt 5), Token 1 TNewline, Token 2 TNewline,
                                     Token 3 (TName "x"), Token 3 TEOF ])
    , ("lexer : fins de ligne Windows", kinds "5\r\n" == Right [TInt 5, TNewline, TEOF])

    , ("lexer : espaces et commentaires ignorés",
        kinds "  1 +\t2 # une somme" == Right [TInt 1, TPlus, TInt 2, TEOF])
    -- Un # dans un texte n'est pas un commentaire.
    , ("lexer : # dans un texte", kinds "\"a # b\"" == Right [TText "a # b", TEOF])

    -- Règle du plus long : "==" n'est pas deux "=", "=>" n'est pas "=" puis ">".
    , ("lexer : symboles de deux caractères",
        kinds "=> == != <= >= .." ==
            Right [TArrow, TEqual, TNotEqual, TLessEqual, TGreaterEqual, TRange, TEOF])
    , ("lexer : symboles d'un caractère",
        kinds "| = , ? ! [ ] { } ( ) < > + - * / %" ==
            Right [ TPipe, TDefine, TComma, TQuestion, TBang, TOpenBracket, TCloseBracket,
                    TOpenBrace, TCloseBrace, TOpenParen, TCloseParen, TLess, TGreater,
                    TPlus, TMinus, TStar, TSlash, TPercent, TEOF ])
    , ("lexer : intervalle sans espaces", kinds "1..5" == Right [TInt 1, TRange, TInt 5, TEOF])

    -- Un nom qui commence comme un mot réservé reste un nom.
    , ("lexer : mots réservés",
        kinds "true false and or not each" == Right [TTrue, TFalse, TAnd, TOr, TNot, TEach, TEOF])
    , ("lexer : noms", kinds "order _x add_one x2 été show" ==
        Right (map TName ["order", "_x", "add_one", "x2", "été", "show"] ++ [TEOF]))
    -- Les entiers n'ont pas de limite de taille.
    , ("lexer : grand entier",
        kinds "123456789012345678901234567890" == Right [TInt 123456789012345678901234567890, TEOF])

    -- Texte Flux : "a\"b\\c\nd"
    , ("lexer : échappements",
        kinds "\"a\\\"b\\\\c\\nd\"" == Right [TText "a\"b\\c\nd", TEOF])
    , ("lexer : texte vide", kinds "\"\"" == Right [TText "", TEOF])

    -- Erreurs
    , ("lexer : texte non fermé (exemple du README)",
        tokenize "\"bonjour | show" == Left (Error 1 "texte non fermé."))
    , ("lexer : un texte tient sur une ligne",
        tokenize "5\n\"abc\n\"" == Left (Error 2 "texte non fermé."))
    , ("lexer : texte terminé par une barre oblique inverse",
        tokenize "\"abc\\" == Left (Error 1 "texte non fermé."))
    , ("lexer : échappement inconnu",
        tokenize "\"a\\tb\"" == Left (Error 1 "échappement inconnu '\\t' dans un texte."))
    , ("lexer : caractère inconnu",
        tokenize "5\n1 @ 2" == Left (Error 2 "caractère inconnu '@'."))
    , ("lexer : un seul point", tokenize "1.5" == Left (Error 1 "caractère inconnu '.'."))
    ]
  where
    -- Les tokens sans leurs lignes.
    kinds source = map tokenKind <$> tokenize source
