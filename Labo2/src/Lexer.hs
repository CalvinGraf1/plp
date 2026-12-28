module Lexer
    ( tokenize
    ) where

import Data.Char (isAlpha, isDigit, isSpace)
import Data.List (isPrefixOf)

import Error (Error (..), Line)
import Token (Token (..), TokenKind (..), keywords, symbols)

-- Transforme le texte d'un programme en tokens. Le dernier est toujours TEOF.
--   tokenize "1 + x" == Right [Token 1 (TInt 1), Token 1 TPlus, Token 1 (TName "x"), Token 1 TEOF]
tokenize :: String -> Either Error [Token]
tokenize = scan 1

-- Lit les tokens un par un. line est la ligne en cours.
scan :: Line -> String -> Either Error [Token]
scan line [] = Right [Token line TEOF] -- Fin du fichier, on renvoie TEOF
scan line source@(c : cs) -- @ permet de garder le caractère courant pour les tests et le reste pour la récursion
    | c == '\n'     = (Token line TNewline :) <$> scan (line + 1) cs -- Retour à la ligne, on ajoute une ligne et on incrémente le compteur de lignes
    | isSpace c     = scan line cs -- On ignore les espaces
    | c == '#'      = scan line (dropWhile (/= '\n') cs) -- Si c'est un commentaire, on ignore tout jusqu'à la fin de la ligne
    | c == '"'      = do -- On lit un texte entre guillemets
        (text, rest) <- scanText line cs
        emit (TText text) rest
    | isDigit c     = let (digits, rest) = span isDigit source -- span lit tous les caractères tant qu'ils sont des chiffres dans la source pour ne pas perdre le 1er caractère
                      in emit (TInt (read digits)) rest -- On convertit les chiffres en Int et on continue à scanner le reste
    | isNameStart c = let (name, rest) = span isNameChar source -- On lit un nom
                      in emit (nameOrKeyword name) rest -- On vérifie si c'est un mot-clé ou un nom et on continue à scanner le reste
    | otherwise     = case [s | s <- symbols, fst s `isPrefixOf` source] of -- On cherche les symboles qui correspondent au début de la source
        (text, kind) : _ -> emit kind (drop (length text) source) -- On prend le premier symbole trouvé et on continue à scanner le reste
        []               -> Left (Error line ("caractère inconnu '" ++ [c] ++ "'."))
  where
    emit kind rest = (Token line kind :) <$> scan line rest

isNameStart :: Char -> Bool
isNameStart c = isAlpha c || c == '_'

isNameChar :: Char -> Bool
isNameChar c = isNameStart c || isDigit c -- 

-- Renvoie le type de token correspondant à un nom ou un mot-clé
nameOrKeyword :: String -> TokenKind
nameOrKeyword name = case lookup name keywords of
    Just keyword -> keyword
    Nothing      -> TName name

-- Lit un texte après son guillemet ouvrant.
-- Renvoie son contenu et ce qui suit le guillemet fermant.
scanText :: Line -> String -> Either Error (String, String)
scanText line source = case source of
    '"' : rest                -> Right ("", rest) -- Fin du texte
    '\\' : 'n' : rest         -> add '\n' rest -- On remplace \\n par un vrai retour à la ligne
    '\\' : c : rest
        | c `elem` ['"', '\\'] -> add c rest -- On remplace \" par " et \\ par \
        | c /= '\n'           -> Left (Error line ("échappement inconnu '\\" ++ [c] ++ "' dans un texte."))
    c : rest
        | c /= '\n'           -> add c rest -- On ajoute le caractère courant et on continue à scanner
    _                         -> Left (Error line "texte non fermé.")
  where
    add c rest = do
        (text, after) <- scanText line rest
        Right (c : text, after)
