module AST
    ( Program,
      Instruction (..),
      Function (..),
      Expr (..),
      UnaryOp (..),
      BinaryOp (..)
    ) where

import Error (Line)

-- Un programme est une liste d'instructions
type Program = [Instruction]

-- Une instruction du programme
data Instruction
    = Define Function           -- double [x] = x * 2
    | Assign Line Expr String   -- 20 => age
    | Evaluate Expr             -- 5 | double | show
    deriving (Show, Eq)

-- Une fonction définie dans le programme
data Function = Function
    { functionLine :: Line,
      functionName :: String,
      parameters   :: [String],
      body         :: Expr
    } deriving (Show, Eq)

-- Une expression. Line permet d'afficher la ligne en cas d'erreur
data Expr
    = IntLit Integer                         -- 42
    | TextLit String                         -- "bonjour"
    | BoolLit Bool                           -- true
    | Var Line String                        -- age
    | Call Line String [Expr]                -- add [5, 1], ou 5 | add [1] qui donne la même chose
    | Unary Line UnaryOp Expr                -- not a
    | Binary Line Expr BinaryOp Expr         -- a + b
    | If Line Expr Expr Expr                 -- age >= 18 ? "oui" ! "non"
    | Each Line Expr String [Instruction]    -- 1..5 | each [i] { ... }
    | Block [Instruction]                    -- { ... }
    deriving (Show, Eq)

-- Les opérateurs placés devant une valeur : -5, not a
data UnaryOp = Negate | Not
    deriving (Show, Eq)

-- Les opérateurs placés entre deux valeurs : a + b
data BinaryOp
    = Add | Sub | Mul | Div | Mod
    | Equal | NotEqual | Less | LessEqual | Greater | GreaterEqual
    | And | Or
    | Range                                  -- 1..5
    deriving (Show, Eq)
