module LoaderSpec (tests) where

import Data.List (isInfixOf)
import System.Exit (ExitCode (..))
import System.Process (readProcessWithExitCode)

import Loader (loadProgram)

-- Ces tests lisent des fichiers et lancent flux : ce sont donc des actions IO.
tests :: [(String, IO Bool)]
tests =
    [ ("loader : exemple.flux contient 11 instructions",
        either (const False) ((== 11) . length) <$> loadProgram "examples/exemple.flux")
    , ("loader : erreur de syntaxe avec sa ligne",
        (== Left "Erreur (ligne 2) : une valeur est attendue après '+'.")
            <$> loadProgram "tests/fichiers/erreur_syntaxe.flux")
    , ("loader : fichier absent", notFound "absent.flux")
    , ("loader : dossier au lieu d'un fichier", notFound "src")

    , ("main : code 0 pour un programme correct",
        (== ExitSuccess) <$> flux ["examples/exemple.flux"])
    -- print affiche le caractère é sous la forme \233.
    , ("main : les accents du fichier sont bien lus",
        (\(_, out, _) -> "n\\233gatif" `isInfixOf` out) <$> runFlux ["examples/exemple.flux"])
    , ("main : code 1 pour une erreur de syntaxe",
        (== ExitFailure 1) <$> flux ["tests/fichiers/erreur_syntaxe.flux"])
    , ("main : code 1 pour un fichier absent", (== ExitFailure 1) <$> flux ["absent.flux"])
    , ("main : code 1 avec trop d'arguments", (== ExitFailure 1) <$> flux ["a.flux", "b.flux"])
    ]
  where
    notFound path =
        (== Left ("Erreur : fichier " ++ path ++ " introuvable."))
            <$> loadProgram path

    -- Lance le programme complet : code de sortie, sortie normale, sortie d'erreur.
    runFlux args = readProcessWithExitCode "runghc" (["-isrc", "src/Main.hs"] ++ args) ""

    -- Seulement le code de sortie.
    flux args = do
        (code, _, _) <- runFlux args
        return code
