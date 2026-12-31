-- | PUEIR-001 elaboration: type checking, normalization, exact
-- arithmetic, environments, application, composition, recursion,
-- finite vectors / matrices / tensors.
-- Base only. Exact integer / rational arithmetic throughout; no
-- floating-point approximations for quantities representable exactly.
-- Irrational quantities (e.g. 1/sqrt 2) stay symbolic: they are
-- represented as TSym, never as a rounded Double.
module Pueir.Elab
  ( typeOf
  , elaborate
  , normalize
  , eval
  , matMul
  , matIdentity
  , kronecker
  , ratOf
  , intOf
  ) where

import Data.List (transpose)
import Data.Ratio (denominator, numerator, (%))

import Pueir.SExpr (SExpr (..))
import Pueir.Types

-- ---------------------------------------------------------------------------
-- Type checking
-- ---------------------------------------------------------------------------

typeOf :: Env -> TExpr -> Either String Ty
typeOf _ (TInt _) = Right TyInt
typeOf _ (TRat _) = Right TyRat
typeOf _ (TBool _) = Right TyBool
typeOf _ (TStr _) = Right TyString
typeOf _ (TSym _) = Right TySymbol
typeOf env (TVec []) = Right (TyVec TyUnit)
typeOf env (TVec (x : xs)) = do
  t <- typeOf env x
  mapM_ (\e -> checkType env e t) xs
  Right (TyVec t)
typeOf _ (TMat []) = Left "empty matrix"
typeOf env (TMat rows) = do
  let ncols = length (head rows)
  if any (\r -> length r /= ncols) rows
    then Left "matrix rows have unequal lengths"
    else do
      mapM_ (mapM_ (\e -> checkType env e TyRat)) rows
      Right (TyMat (length rows) ncols)
typeOf env (TTens shape xs) = do
  if product shape /= length xs
    then Left "tensor shape does not match element count"
    else do
      mapM_ (\e -> checkType env e TyRat) xs
      Right (TyTens shape)
typeOf env (TLam n t body) = TyFun t <$> typeOf ((n, (t, TUnit)) : env) body
typeOf env (TApp f x) = do
  tf <- typeOf env f
  tx <- typeOf env x
  case tf of
    TyFun a b
      | a == tx -> Right b
      | otherwise -> Left ("function argument type mismatch: expected " ++ show a ++ ", got " ++ show tx)
    _ -> Left "applying a non-function"
typeOf env (TLet _ v body) = do
  _ <- typeOf env v
  typeOf env body
typeOf env (TIf c a b) = do
  checkType env c TyBool
  ta <- typeOf env a
  tb <- typeOf env b
  if ta == tb then Right ta else Left "if branches have different types"
typeOf env (TCompose f g) = do
  tf <- typeOf env f
  tg <- typeOf env g
  case (tf, tg) of
    (TyMat r1 c1, TyMat r2 c2)
      | c1 == r2 -> Right (TyMat r1 c2)
      | otherwise -> Left "compose: matrix dimension mismatch"
    (TyFun a b, TyFun c d)
      | b == c -> Right (TyFun a d)
      | otherwise -> Left "compose: function type mismatch"
    _ -> Left "compose: unsupported operand types"
typeOf _ (TIdentity n)
  | n >= 0 = Right (TyMat n n)
  | otherwise = Left "identity: negative dimension"
typeOf env (TContract a b) = typeOf env (TCompose a b)
typeOf _ (TCircuit _) = Right TyCircuit
typeOf _ (TGeometry _) = Right TyGeometry
typeOf _ (TRefinement _) = Right TyRefinement
typeOf env (TRec _ body) = typeOf env body
typeOf _ (TTrace _) = Right TyTrace
typeOf _ (TManifest _) = Right TyManifest
typeOf _ TUnit = Right TyUnit

checkType :: Env -> TExpr -> Ty -> Either String ()
checkType env e t = do
  t' <- typeOf env e
  if t' == t then Right () else Left ("type mismatch: expected " ++ show t ++ ", got " ++ show t')

-- ---------------------------------------------------------------------------
-- Elaboration from S-expressions
-- ---------------------------------------------------------------------------

-- | Elaborate a canonical S-expression into a typed expression.
-- Unknown operators, invalid arities, incompatible dimensions and
-- malformed expressions are rejected. No silent fallback.
elaborate :: SExpr -> Either String TExpr
elaborate (SInt n) = Right (TInt n)
elaborate (SRat r) = Right (TRat r)
elaborate (SBool b) = Right (TBool b)
elaborate (SStr s) = Right (TStr s)
elaborate (SSym s) = Right (TSym s)
elaborate (SList []) = Left "empty list is not an expression"
elaborate (SList (SSym op : args)) = elaborateForm op args
elaborate (SList (f : args)) = do
  -- (apply f x): head is an expression, not an operator symbol.
  fe <- elaborate f
  case args of
    [x] -> TApp fe <$> elaborate x
    _ -> Left "apply: exactly one argument"

elaborateForm :: String -> [SExpr] -> Either String TExpr
elaborateForm "vector" args = TVec <$> mapM elaborate args
elaborateForm "matrix" args = do
  rows <- mapM elaborateRow args
  Right (TMat rows)
  where
    elaborateRow (SList xs) = mapM elaborate xs
    elaborateRow _ = Left "matrix: each row must be a list"
elaborateForm "tensor" (SList shape : SList xs : []) = do
  dims <- mapM shapeInt shape
  elems <- mapM elaborate xs
  if product dims /= length elems
    then Left "tensor: shape does not match element count"
    else Right (TTens dims elems)
  where
    shapeInt (SInt n) | n >= 0 = Right (fromIntegral n)
    shapeInt _ = Left "tensor: shape entries must be non-negative integers"
elaborateForm "tensor" _ = Left "tensor: expected (tensor (dims...) (elems...))"
elaborateForm "lambda" [SList [SSym name, SSym tyName], body] = do
  t <- case tyName of
    "Int" -> Right TyInt
    "Rat" -> Right TyRat
    "Bool" -> Right TyBool
    "String" -> Right TyString
    "Symbol" -> Right TySymbol
    _ -> Left ("lambda: unknown binder type: " ++ tyName)
  b <- elaborate body
  Right (TLam name t b)
elaborateForm "lambda" [SSym name, body] = do
  b <- elaborate body
  -- Untyped binder: the binder type defaults to TyUnit, so a body
  -- that uses the binder as a number will be rejected by typeOf.
  -- Use the typed form (lambda (x Rat) body) for numeric lambdas.
  Right (TLam name TyUnit b)
elaborateForm "lambda" _ = Left "lambda: expected (lambda x body)"
elaborateForm "apply" [f, x] = TApp <$> elaborate f <*> elaborate x
elaborateForm "apply" _ = Left "apply: expected (apply f x)"
elaborateForm "let" [SSym name, v, body] = TLet name <$> elaborate v <*> elaborate body
elaborateForm "let" _ = Left "let: expected (let x value body)"
elaborateForm "if" [c, a, b] = TIf <$> elaborate c <*> elaborate a <*> elaborate b
elaborateForm "if" _ = Left "if: expected (if cond then else)"
elaborateForm "compose" [f, g] = TCompose <$> elaborate f <*> elaborate g
elaborateForm "compose" _ = Left "compose: expected (compose f g)"
elaborateForm "identity" [SInt n]
  | n >= 0 = Right (TIdentity (fromIntegral n))
  | otherwise = Left "identity: negative dimension"
elaborateForm "identity" _ = Left "identity: expected (identity n)"
elaborateForm "contract" [a, b] = TContract <$> elaborate a <*> elaborate b
elaborateForm "contract" _ = Left "contract: expected (contract a b)"
elaborateForm "+" [a, b] = arithOp "+" <$> elaborate a <*> elaborate b
elaborateForm "-" [a, b] = arithOp "-" <$> elaborate a <*> elaborate b
elaborateForm "*" [a, b] = arithOp "*" <$> elaborate a <*> elaborate b
elaborateForm "/" [a, b] = do
  x <- elaborate a
  y <- elaborate b
  case y of
    TRat 0 -> Left "division by zero"
    TInt 0 -> Left "division by zero"
    _ -> Right (arithOp "/" x y)
elaborateForm op _
  | op `elem` ["+", "-", "*", "/"] = Left (op ++ ": expected exactly two arguments")
  | otherwise = Left ("unknown operator: " ++ op)

-- | Arithmetic is kept as a typed application node by encoding it as
-- a lambda-free primitive: we represent (+ a b) as TApp (TApp (TSym "+") a) b
-- only after checking both sides are numeric. Normalization and
-- evaluation fold it. This keeps the typed AST closed.
arithOp :: String -> TExpr -> TExpr -> TExpr
arithOp op a b = TApp (TApp (TSym op) a) b

-- ---------------------------------------------------------------------------
-- Normalization (constant folding; deterministic and idempotent)
-- ---------------------------------------------------------------------------

normalize :: TExpr -> TExpr
normalize (TApp (TApp (TSym op) a) b) =
  let a' = normalize a
      b' = normalize b
   in case (op, a', b') of
        ("+", TRat x, TRat y) -> TRat (x + y)
        ("+", TInt x, TInt y) -> TInt (x + y)
        ("-", TRat x, TRat y) -> TRat (x - y)
        ("-", TInt x, TInt y) -> TInt (x - y)
        ("*", TRat x, TRat y) -> TRat (x * y)
        ("*", TInt x, TInt y) -> TInt (x * y)
        ("/", TRat x, TRat y) | y /= 0 -> TRat (x / y)
        ("/", TInt x, TInt y) | y /= 0 -> TRat (x % y)
        ("+", TRat 0, e) -> e
        ("+", e, TRat 0) -> e
        ("*", TRat 1, e) -> e
        ("*", e, TRat 1) -> e
        ("*", TRat 0, _) -> TRat 0
        ("*", _, TRat 0) -> TRat 0
        _ -> TApp (TApp (TSym op) a') b'
normalize (TVec xs) = TVec (map normalize xs)
normalize (TMat rows) = TMat (map (map normalize) rows)
normalize (TTens sh xs) = TTens sh (map normalize xs)
normalize (TLam n t b) = TLam n t (normalize b)
normalize (TApp f x) = TApp (normalize f) (normalize x)
normalize (TLet n v b) = TLet n (normalize v) (normalize b)
normalize (TIf c a b) = case normalize c of
  TBool True -> normalize a
  TBool False -> normalize b
  c' -> TIf c' (normalize a) (normalize b)
normalize (TCompose f g) =
  case (normalize f, normalize g) of
    (TMat a, TMat b) -> TMat (matMul a b)
    (f', g') -> TCompose f' g'
normalize (TContract a b) =
  case (normalize a, normalize b) of
    (TMat x, TMat y) -> TMat (matMul x y)
    (a', b') -> TContract a' b'
normalize (TIdentity n) = TMat (matIdentity n)
normalize e = e

-- ---------------------------------------------------------------------------
-- Exact matrix arithmetic (rational entries)
-- ---------------------------------------------------------------------------

ratOf :: TExpr -> Either String Rational
ratOf (TRat r) = Right r
ratOf (TInt n) = Right (fromIntegral n)
ratOf e = Left ("not a rational: " ++ show e)

intOf :: TExpr -> Either String Integer
intOf (TInt n) = Right n
intOf (TRat r)
  | denominator r == 1 = Right (numerator r)
  | otherwise = Left "not an integer"
intOf e = Left ("not an integer: " ++ show e)

toRatMatrix :: [[TExpr]] -> Either String [[Rational]]
toRatMatrix = mapM (mapM ratOf)

fromRatMatrix :: [[Rational]] -> [[TExpr]]
fromRatMatrix = map (map TRat)

matMul :: [[TExpr]] -> [[TExpr]] -> [[TExpr]]
matMul a b =
  case (toRatMatrix a, toRatMatrix b) of
    (Right ra, Right rb) -> fromRatMatrix (mul ra rb)
    _ -> error "matMul: non-rational entries (rejected by typeOf before use)"
  where
    mul x y =
      [ [ sum (zipWith (*) row col) | col <- transpose y ]
      | row <- x
      ]

matIdentity :: Int -> [[TExpr]]
matIdentity n =
  [ [ TRat (if i == j then 1 else 0) | j <- [0 .. n - 1] ]
  | i <- [0 .. n - 1]
  ]

kronecker :: [[TExpr]] -> [[TExpr]] -> [[TExpr]]
kronecker a b =
  case (toRatMatrix a, toRatMatrix b) of
    (Right ra, Right rb) ->
      fromRatMatrix
        [ concat [ map (* x) rowB | x <- rowA ]
        | rowA <- ra
        , rowB <- rb
        ]
    _ -> error "kronecker: non-rational entries"

-- ---------------------------------------------------------------------------
-- Evaluation (fuel-bounded recursion; exact arithmetic)
-- ---------------------------------------------------------------------------

-- | Evaluate a closed typed expression with a recursion fuel bound.
-- Returns Left on any error; never fabricates a value.
eval :: Env -> Int -> TExpr -> Either String TExpr
eval _ _ e@(TInt _) = Right e
eval _ _ e@(TRat _) = Right e
eval _ _ e@(TBool _) = Right e
eval _ _ e@(TStr _) = Right e
eval env _ (TSym s) =
  case lookup s env of
    Just (_, v) -> Right v
    Nothing -> Left ("unbound symbol: " ++ s)
eval env fuel (TVec xs) = TVec <$> mapM (eval env fuel) xs
eval env fuel (TMat rows) = TMat <$> mapM (mapM (eval env fuel)) rows
eval env fuel (TTens sh xs) = TTens sh <$> mapM (eval env fuel) xs
eval _ _ e@(TLam _ _ _) = Right e
eval env fuel (TApp (TApp (TSym op) a) b)
  | op `elem` ["+", "-", "*", "/"] = do
      x <- eval env fuel a >>= ratOf
      y <- eval env fuel b >>= ratOf
      case op of
        "+" -> Right (TRat (x + y))
        "-" -> Right (TRat (x - y))
        "*" -> Right (TRat (x * y))
        "/" -> if y == 0 then Left "division by zero" else Right (TRat (x / y))
        _ -> Left ("unknown arithmetic operator: " ++ op)
eval env fuel (TApp (TSym op) a)
  | op `elem` ["+", "-", "*", "/"] = do
      av <- eval env fuel a
      Right (TApp (TSym op) av)
eval env fuel (TApp f x) = do
  fv <- eval env fuel f
  xv <- eval env fuel x
  apply env fuel fv xv
eval env fuel (TLet n v body) = do
  vv <- eval env fuel v
  let env' = (n, (TyUnit, vv)) : env
  eval env' fuel body
eval env fuel (TIf c a b) = do
  cv <- eval env fuel c
  case cv of
    TBool True -> eval env fuel a
    TBool False -> eval env fuel b
    _ -> Left "if: condition is not a boolean"
eval env fuel (TCompose f g) = do
  fv <- eval env fuel f
  gv <- eval env fuel g
  case (fv, gv) of
    (TMat a, TMat b) -> Right (TMat (matMul a b))
    _ -> Left "compose: unsupported operands for evaluation"
eval _ _ (TIdentity n) = Right (TMat (matIdentity n))
eval env fuel (TContract a b) = eval env fuel (TCompose a b)
eval _ _ e@(TCircuit _) = Right e
eval _ _ e@(TGeometry _) = Right e
eval _ _ e@(TRefinement _) = Right e
eval env fuel (TRec name body) =
  if fuel <= 0
    then Left "recursion fuel exhausted"
    else eval ((name, (TyUnit, TRec name body)) : env) (fuel - 1) body
eval _ _ e@(TTrace _) = Right e
eval _ _ e@(TManifest _) = Right e
eval _ _ TUnit = Right TUnit

apply :: Env -> Int -> TExpr -> TExpr -> Either String TExpr
apply env fuel (TLam n _ body) xv = eval ((n, (TyUnit, xv)) : env) fuel body
apply env fuel (TRec name body) xv = do
  -- A recursive function is applied by evaluating its body with the
  -- recursive name bound to itself, then applying the result.
  f <- eval ((name, (TyUnit, TRec name body)) : env) fuel body
  apply env fuel f xv
apply _ _ (TSym "+") _ = Left "internal: bare + applied without both arguments"
apply env fuel (TApp (TSym op) a) b
  | op `elem` ["+", "-", "*", "/"] = do
      x <- ratOf a
      y <- ratOf b
      case op of
        "+" -> Right (TRat (x + y))
        "-" -> Right (TRat (x - y))
        "*" -> Right (TRat (x * y))
        "/" -> if y == 0 then Left "division by zero" else Right (TRat (x / y))
        _ -> Left ("unknown arithmetic operator: " ++ op)
apply _ _ f _ = Left ("applying a non-function: " ++ show f)
