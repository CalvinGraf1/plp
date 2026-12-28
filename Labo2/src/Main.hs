module Main (main) where

import Control.Monad (when)
import GHC.IO.Encoding (setLocaleEncoding)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.Info (os)
import System.IO (hPutStrLn, stderr, utf8)
import System.Process (callCommand)

import Loader (loadProgram)

-- Il faut que Haskell lise et écrive en UTF-8 et que la console Windows lise de l'UTF-8, sinon les 
-- accents sont mal affichés. Déjà ok sur Mac et Linux.
setupConsole :: IO ()
setupConsole = do
    when (os == "mingw32") (callCommand "chcp 65001 > nul") -- "mingw32" = Windows
    setLocaleEncoding utf8

main :: IO ()
main = do
    setupConsole
    args <- getArgs
    case args of
        [path] -> runFile path
        _      -> failWith "utilisation : flux programme.flux"

-- À faire : pour l'instant, affiche l'arbre de syntaxe au lieu d'exécuter le programme
runFile :: FilePath -> IO ()
runFile path = do
    loaded <- loadProgram path
    case loaded of
        Left message  -> failWith message
        Right program -> mapM_ print program

-- Affiche un message d'erreur et quitte avec un code d'échec proprment
failWith :: String -> IO ()
failWith message = do
    hPutStrLn stderr message
    exitFailure
