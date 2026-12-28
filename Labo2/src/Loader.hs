module Loader
    ( loadProgram
    ) where

import System.Directory (doesFileExist)

import AST (Program)
import Error (showError)
import Lexer (tokenize)
import Parser (parse)

-- Lit un fichier Flux et le transforme en arbre de syntaxe. Renvoie le message ou l'erreur à afficher
loadProgram :: FilePath -> IO (Either String Program)
loadProgram path = do
    exists <- doesFileExist path -- Vérifie que le fichier existe et renvoie un message d'erreur sinon
    if exists
        then do
            text <- readFile path
            case tokenize text >>= parse of
                Left err      -> return (Left (showError err))
                Right program -> return (Right program)
        else return (Left ("Erreur : fichier " ++ path ++ " introuvable."))
