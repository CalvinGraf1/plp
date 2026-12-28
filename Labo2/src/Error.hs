module Error
    ( Line,
      Error (..),
      showError
    ) where

-- Numéro de ligne dans le fichier source (on commence à 1)
type Line = Int

data Error = Error
    { errorLine    :: Line,
      errorMessage :: String
    } deriving (Show, Eq)

showError :: Error -> String
showError err = "Erreur (ligne " ++ show (errorLine err) ++ ") : " ++ errorMessage err
