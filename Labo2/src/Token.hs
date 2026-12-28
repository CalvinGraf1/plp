module Token
    ( Token (..),
      TokenKind (..),
      keywords,
      symbols,
      describe
    ) where

import Error (Line)

-- Un token et la ligne où il se trouve
data Token = Token
    { tokenLine :: Line,
      tokenKind :: TokenKind
    } deriving (Show, Eq)

-- Le type de token
data TokenKind
    = TInt Integer      -- 42
    | TText String      -- "bonjour" (sans les guillemets)
    | TName String      -- total, double, show
    -- Mots réservés
    | TTrue | TFalse | TAnd | TOr | TNot | TEach
    -- Symboles du langage
    | TPipe | TArrow | TDefine | TComma | TQuestion | TBang
    | TOpenBracket | TCloseBracket
    | TOpenBrace | TCloseBrace
    | TOpenParen | TCloseParen
    -- Opérateurs
    | TEqual | TNotEqual | TLess | TLessEqual | TGreater | TGreaterEqual
    | TRange | TPlus | TMinus | TStar | TSlash | TPercent
    -- Fin de ligne et fin du fichier
    | TNewline | TEOF
    deriving (Show, Eq)

-- Renvoie le type de token correspondant à un nom ou un mot-clé
keywords :: [(String, TokenKind)]
keywords =
    [ ("true", TTrue), ("false", TFalse), ("and", TAnd),
      ("or", TOr), ("not", TNot), ("each", TEach)
    ]


-- Les symboles de deux caractères sont en premier pour que le lexer prenne le premier
-- qui correspond, donc "==" est bien lu comme TEqual et pas comme deux TDefine.
symbols :: [(String, TokenKind)]
symbols =
    [ ("=>", TArrow), ("==", TEqual), ("!=", TNotEqual),
      ("<=", TLessEqual), (">=", TGreaterEqual), ("..", TRange),
      ("|", TPipe), ("=", TDefine), (",", TComma), ("?", TQuestion), ("!", TBang),
      ("[", TOpenBracket), ("]", TCloseBracket),
      ("{", TOpenBrace), ("}", TCloseBrace),
      ("(", TOpenParen), (")", TCloseParen),
      ("<", TLess), (">", TGreater),
      ("+", TPlus), ("-", TMinus), ("*", TStar), ("/", TSlash), ("%", TPercent)
    ]

-- Texte d'un token dans un message d'erreur
describe :: TokenKind -> String
describe kind = case kind of
    TInt n   -> quote (show n)
    TText s  -> "\"" ++ s ++ "\""
    TName n  -> quote n
    TNewline -> "la fin de ligne"
    TEOF     -> "la fin du fichier"
    _        -> concat [quote text | (text, k) <- keywords ++ symbols, k == kind]
  where
    quote text = "'" ++ text ++ "'"
