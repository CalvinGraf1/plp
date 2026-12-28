module Parser
    ( parse
    ) where

import AST
import Error (Error (..), Line)
import Token (Token (..), TokenKind (..), describe)

-- Reçoit les tokens à lire et renvoie ce qui a été construit avec les tokens restants, ou une erreur
type Parser a = [Token] -> Either Error (a, [Token])

-- Transforme les tokens d'un programme en arbre de syntaxe
parse :: [Token] -> Either Error Program
parse tokens = do
    (program, _) <- parseInstructions TEOF tokens -- On ignore le reste, tout a été lu
    Right program


-- Lit les instructions jusqu'au token end (TEOF pour un programme, TCloseBrace pour un bloc)
parseInstructions :: TokenKind -> Parser [Instruction]
parseInstructions end tokens
    | kindOf start == end = Right ([], drop 1 start) -- C'est la fin, on passe le token end
    | kindOf start == TEOF = Left (unexpected (describe end ++ " est attendu") start) -- Il manque le "}" d'un bloc
    | otherwise = do
        (instruction, rest) <- parseInstruction start
        if kindOf rest `elem` [TNewline, end] -- Une seule instruction par ligne
            then do
                (others, rest') <- parseInstructions end rest -- On lit les instructions suivantes
                Right (instruction : others, rest')
            else Left (unexpected "une fin de ligne est attendue" rest)
  where
    start = dropWhile (\t -> tokenKind t == TNewline) tokens -- On saute les lignes vides

-- Lit une définition, une affectation ou une simple expression
parseInstruction :: Parser Instruction
parseInstruction tokens
    | isDefinition tokens = parseDefinition tokens
    | otherwise = do
        (value, rest) <- parseExpr tokens
        if kindOf rest == TArrow -- Avec un "=>", c'est une affectation : 20 => age
            then do
                (name, rest') <- parseName (drop 1 rest)
                Right (Assign (lineOf rest) value name, rest')
            else Right (Evaluate value, rest)

-- Cherche un "=" après le "]" pour différencier "add [a, b] = ..." de "add [2, 3]"
isDefinition :: [Token] -> Bool
isDefinition (Token _ (TName _) : Token _ TOpenBracket : rest) =
    kindOf (drop 1 (dropWhile insideBrackets rest)) == TDefine
  where
    insideBrackets t = tokenKind t `notElem` [TCloseBracket, TNewline, TEOF] -- On s'arrête au "]" ou à la fin de la ligne
isDefinition _ = False

-- Lit une définition de fonction : double [x] = x * 2
parseDefinition :: Parser Instruction
parseDefinition tokens = do
    (name, rest1)   <- parseName tokens
    (params, rest2) <- parseBracketed parseName rest1
    _               <- expect TDefine rest2 -- On vérifie qu'il y a un "="
    (value, rest3)  <- parseAfter parseExpr rest2 -- On passe le "=" et on lit le corps de la fonction
    Right (Define (Function (lineOf tokens) name params value), rest3)

-- Lit un bloc : des instructions entre "{" et "}"
parseBlock :: Parser [Instruction]
parseBlock tokens = do
    rest <- expect TOpenBrace tokens
    parseInstructions TCloseBrace rest

-- Lit une expression et tous les "|" qui la suivent : 5 | double | show
parseExpr :: Parser Expr
parseExpr tokens = parseCondition tokens >>= continue
  where
    continue (value, rest)
        | kindOf rest == TPipe = parseTarget value rest >>= continue -- On lit ce qui suit le "|" et on recommence
        | otherwise            = Right (value, rest) -- Plus de "|", c'est fini

-- Lit la fonction ou le each après le "|". value est ce qu'il y a à gauche du "|"
parseTarget :: Expr -> Parser Expr
parseTarget value tokens = case drop 1 tokens of -- On passe le "|"
    Token line TEach : rest -> do -- 1..5 | each [i] { ... }
        rest1         <- expect TOpenBracket rest
        (name, rest2) <- parseName rest1
        rest3         <- expect TCloseBracket rest2
        (block, rest4) <- parseBlock rest3
        Right (Each line value name block, rest4)
    Token line (TName name) : rest
        | kindOf rest == TOpenBracket -> do -- 5 | add [1] devient add [5, 1]
            (args, rest') <- parseBracketed parseExpr rest
            Right (Call line name (value : args), rest')
        | otherwise -> Right (Call line name [value], rest) -- 5 | show devient show [5]
    _ -> Left (missingAfter "un nom de fonction est attendu" tokens)

-- Lit une condition : age >= 18 ? "oui" ! "non"
parseCondition :: Parser Expr
parseCondition tokens = do
    (test, rest) <- parseOr tokens
    if kindOf rest == TQuestion
        then do
            (yes, rest1) <- parseAfter parseCondition rest
            _            <- expect TBang rest1 -- On vérifie qu'il y a un "!"
            (no, rest2)  <- parseAfter parseCondition rest1
            Right (If (lineOf rest) test yes no, rest2)
        else Right (test, rest) -- Pas de "?", on renvoie juste l'expression lue

-- Lit des "or" : a or b
parseOr :: Parser Expr
parseOr = parseLeftAssoc [(TOr, Or)] parseAnd

-- Lit des "and" : a and b
parseAnd :: Parser Expr
parseAnd = parseLeftAssoc [(TAnd, And)] parseNot

-- Lit un "not" : not a
parseNot :: Parser Expr
parseNot = parsePrefix TNot Not parseComparison

-- Lit une comparaison : a < b
parseComparison :: Parser Expr
parseComparison = parseNonAssoc
    [ (TEqual, Equal), (TNotEqual, NotEqual),
      (TLess, Less), (TLessEqual, LessEqual),
      (TGreater, Greater), (TGreaterEqual, GreaterEqual)
    ] parseRange

-- Lit un intervalle : 1..5
parseRange :: Parser Expr
parseRange = parseNonAssoc [(TRange, Range)] parseSum

-- Lit des additions et des soustractions : a + b - c
parseSum :: Parser Expr
parseSum = parseLeftAssoc [(TPlus, Add), (TMinus, Sub)] parseProduct

-- Lit des multiplications, des divisions et des modulos : a * b / c % d
parseProduct :: Parser Expr
parseProduct = parseLeftAssoc [(TStar, Mul), (TSlash, Div), (TPercent, Mod)] parseUnary

-- Lit un "-" devant une valeur : -5
parseUnary :: Parser Expr
parseUnary = parsePrefix TMinus Negate parseValue

-- Lit une valeur : nombre, texte, booléen, variable, appel, parenthèses ou bloc
parseValue :: Parser Expr
parseValue tokens = case tokens of
    Token _ (TInt n) : rest  -> Right (IntLit n, rest)
    Token _ (TText s) : rest -> Right (TextLit s, rest)
    Token _ TTrue : rest     -> Right (BoolLit True, rest)
    Token _ TFalse : rest    -> Right (BoolLit False, rest)
    Token line (TName name) : rest
        | kindOf rest == TOpenBracket -> do -- Un nom suivi de "[" est un appel de fonction
            (args, rest') <- parseBracketed parseExpr rest
            Right (Call line name args, rest')
        | otherwise -> Right (Var line name, rest) -- Sinon, c'est une variable
    Token _ TOpenParen : _ -> do
        (value, rest) <- parseAfter parseExpr tokens -- On passe la "(" et on lit l'expression
        rest'         <- expect TCloseParen rest
        Right (value, rest')
    Token _ TOpenBrace : _ -> do
        (block, rest) <- parseBlock tokens
        Right (Block block, rest)
    _ -> Left (unexpected "une valeur est attendue" tokens)

-- Des opérateurs avec leur équivalent dans l'arbre
type Operators = [(TokenKind, BinaryOp)]

-- Lit plusieurs opérations à la suite, en commençant par la gauche : a - b - c donne (a - b) - c
parseLeftAssoc :: Operators -> Parser Expr -> Parser Expr
parseLeftAssoc operators operand tokens = operand tokens >>= continue
  where
    continue (left, rest) = case lookup (kindOf rest) operators of
        Nothing -> Right (left, rest) -- Plus d'opérateur, c'est fini
        Just op -> parseRight op operand left rest >>= continue -- On lit la partie droite et on recommence

-- Lit une seule opération : a < b < c est une erreur
parseNonAssoc :: Operators -> Parser Expr -> Parser Expr
parseNonAssoc operators operand tokens = do
    (left, rest) <- operand tokens
    case lookup (kindOf rest) operators of
        Nothing -> Right (left, rest)
        Just op -> do
            (expr, rest') <- parseRight op operand left rest
            case lookup (kindOf rest') operators of -- On vérifie qu'il n'y a pas un deuxième opérateur
                Nothing -> Right (expr, rest')
                Just _  -> Left (Error (lineOf rest')
                    (describe (kindOf rest') ++ " ne s'enchaîne pas avec " ++ describe (kindOf rest) ++ "."))

-- Lit la partie droite d'une opération. left est la partie gauche, déjà lue
parseRight :: BinaryOp -> Parser Expr -> Expr -> Parser Expr
parseRight op operand left tokens = do
    (right, rest) <- parseAfter operand tokens
    Right (Binary (lineOf tokens) left op right, rest)

-- Lit un opérateur placé devant une valeur : not a, -5
parsePrefix :: TokenKind -> UnaryOp -> Parser Expr -> Parser Expr
parsePrefix kind op next tokens
    | kindOf tokens == kind = do
        (operand, rest) <- parseAfter (parsePrefix kind op next) tokens -- Récursif pour accepter "not not a"
        Right (Unary (lineOf tokens) op operand, rest)
    | otherwise = next tokens -- Pas d'opérateur, on passe au niveau suivant

-- Lit une liste entre crochets. element est la fonction qui lit un élément de la liste
parseBracketed :: Parser a -> Parser [a]
parseBracketed element tokens = do
    rest <- expect TOpenBracket tokens
    if kindOf rest == TCloseBracket
        then Right ([], drop 1 rest) -- La liste est vide
        else elements rest
  where
    elements rest = do
        (x, rest1) <- element rest
        if kindOf rest1 == TComma -- Après une virgule, il y a un autre élément
            then do
                (xs, rest2) <- elements (drop 1 rest1)
                Right (x : xs, rest2)
            else do
                rest2 <- expect TCloseBracket rest1
                Right ([x], rest2)

-- Lit un nom
parseName :: Parser String
parseName (Token _ (TName name) : rest) = Right (name, rest)
parseName tokens                        = Left (unexpected "un nom est attendu" tokens)

-- Passe le premier token (un "+" par exemple) et lit l'expression qui le suit
parseAfter :: Parser Expr -> Parser Expr
parseAfter parser tokens
    | startsExpr (kindOf rest) = parser rest
    | otherwise                = Left (missingAfter "une valeur est attendue" tokens)
  where
    rest = drop 1 tokens

-- Vérifie si une expression peut commencer par ce token
startsExpr :: TokenKind -> Bool
startsExpr kind = case kind of
    TInt _  -> True
    TText _ -> True
    TName _ -> True
    _       -> kind `elem` [TTrue, TFalse, TNot, TMinus, TOpenParen, TOpenBrace]

-- Vérifie que le premier token est le bon et renvoie les tokens suivants
expect :: TokenKind -> [Token] -> Either Error [Token]
expect kind tokens
    | kindOf tokens == kind = Right (drop 1 tokens)
    | otherwise             = Left (unexpected (describe kind ++ " est attendu") tokens)

-- Premier token

-- Renvoie le premier token de la liste
firstToken :: [Token] -> Token
firstToken (token : _) = token
firstToken []          = Token 1 TEOF -- N'arrive pas en pratique, le lexer met toujours un TEOF à la fin

-- Renvoie le type du premier token
kindOf :: [Token] -> TokenKind
kindOf = tokenKind . firstToken

-- Renvoie la ligne du premier token
lineOf :: [Token] -> Line
lineOf = tokenLine . firstToken

-- Le premier token n'est pas le bon : ']' est attendu à la place de '2'.
unexpected :: String -> [Token] -> Error
unexpected expected tokens =
    Error (lineOf tokens) (expected ++ " à la place de " ++ describe (kindOf tokens) ++ ".")

-- Il manque quelque chose après le premier token : une valeur est attendue après '+'.
missingAfter :: String -> [Token] -> Error
missingAfter expected tokens =
    Error (lineOf tokens) (expected ++ " après " ++ describe (kindOf tokens) ++ ".")
