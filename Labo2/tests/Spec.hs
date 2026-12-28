module Main (main) where

-- Tests à lancer depuis Labo2 avec : runghc -isrc -itests tests/Spec.hs

import System.Exit (exitFailure)

import qualified LexerSpec
import qualified LoaderSpec
import qualified ParserSpec

-- Affiche les tests qui échouent et quitte avec un code d'échec s'il y en a.
main :: IO ()
main = do
    loaderResults <- mapM runTest LoaderSpec.tests
    let results = LexerSpec.tests ++ ParserSpec.tests ++ loaderResults
        failed  = [name | (name, ok) <- results, not ok]
    mapM_ (putStrLn . ("ECHEC : " ++)) failed
    putStrLn (show (length results - length failed) ++ "/" ++ show (length results) ++ " tests reussis")
    if null failed then return () else exitFailure
  where
    runTest (name, action) = do
        ok <- action
        return (name, ok)
