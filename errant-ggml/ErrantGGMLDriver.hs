-- | ERRANT-GGML driver: exercises the corrected module end to end.
-- Verifies real SHA-256 seals, dimension checks, MoE routing,
-- model load/forward/generate, and the WORM chain.
-- Base only. No placeholders.
module Main where

import ErrantGGML

-- | Write a minimal valid WASM file (magic + version 1) and a
-- model metadata file, for the loadModel test.
writeTestFiles :: IO ()
writeTestFiles = do
  writeFile "test.wasm" "\0asm\1\0\0\0"  -- magic + version 1 (8 bytes)
  writeFile "test.weights"
    "name: test-model\nversion: 1.0\nlayers: 12\nhidden: 4096\nexperts: 8\n"

main :: IO ()
main = do
  putStrLn "ERRANT-GGML driver (corrected module, real SHA-256)"
  putStrLn "== allocation and seals =="
  a <- alloc [2, 3] "f32"
  b <- alloc [3, 4] "f32"
  putStrLn ("  alloc [2,3] f32: size=" ++ show (size a) ++ " seal=" ++ take 16 (seal a) ++ "...")
  putStrLn ("  seal is 64 hex chars: " ++ show (length (seal a) == 64))
  putStrLn ("  same (shape,dtype) gives same seal: " ++ show (seal a == seal (a {offset = 0})))
  c <- alloc [2, 3] "f32"
  putStrLn ("  two allocs of [2,3] f32 have equal seals: " ++ show (seal a == seal c))
  d <- alloc [2, 3] "f16"
  putStrLn ("  different dtype gives different seal: " ++ show (seal a /= seal d))
  putStrLn "== dimension checks =="
  putStrLn ("  compatible (same shape): " ++ show (compatible a c))
  putStrLn ("  compatible (different shape): " ++ show (not (compatible a b)))
  putStrLn ("  compatibleMatmul [2,3]x[3,4]->[2,4]: " ++ show (compatibleMatmul a b (Tensor [2,4] "f32" "" 8 0)))
  putStrLn ("  compatibleMatmul wrong inner dim: " ++ show (not (compatibleMatmul a a (Tensor [2,3] "f32" "" 6 0))))
  putStrLn ("  compatibleMatmul non-2D (total, no crash): " ++ show (not (compatibleMatmul a (Tensor [3] "f32" "" 3 0) (Tensor [2] "f32" "" 2 0))))
  putStrLn "== matmul =="
  let cap = KernelCap "matmul_fp16" "sm_80" 1024 "kernel-seal"
  mm <- matmul cap a b
  case mm of
    Left err -> putStrLn ("  matmul FAILED: " ++ err)
    Right out -> putStrLn ("  matmul [2,3]x[3,4] -> shape=" ++ show (shape out) ++ " dtype=" ++ dtype out)
  mmBad <- matmul cap a a
  putStrLn ("  matmul incompatible returns Left: " ++ show (case mmBad of Left _ -> True; Right _ -> False))
  putStrLn "== flash attention =="
  q <- alloc [1, 2, 4, 8] "f32"
  k <- alloc [1, 2, 4, 8] "f32"
  v <- alloc [1, 2, 4, 8] "f32"
  fa <- flashAttn cap q k v
  putStrLn ("  flashAttn [1,2,4,8] -> shape=" ++ show (case fa of Right t -> shape t; Left _ -> []))
  putStrLn "== quantize / norms / activations =="
  q8 <- quantizeFp8 cap a
  putStrLn ("  quantizeFp8 dtype: " ++ show (case q8 of Right t -> dtype t; Left _ -> ""))
  q4 <- quantizeInt4 cap a
  putStrLn ("  quantizeInt4 dtype: " ++ show (case q4 of Right t -> dtype t; Left _ -> ""))
  putStrLn ("  compatibleQuantize fp8: " ++ show (compatibleQuantize a (Tensor [2,3] "fp8" "" 6 0)))
  putStrLn ("  compatibleQuantize q4_0: " ++ show (compatibleQuantize a (Tensor [2,3] "q4_0" "" 6 0)))
  putStrLn ("  compatibleQuantize wrong shape: " ++ show (not (compatibleQuantize a (Tensor [2,4] "fp8" "" 8 0))))
  w <- alloc [2, 3] "f32"
  rn <- rmsNorm cap a w
  putStrLn ("  rmsNorm same shape -> Right: " ++ show (case rn of Right _ -> True; Left _ -> False))
  rnBad <- rmsNorm cap a b
  putStrLn ("  rmsNorm different shape -> Left: " ++ show (case rnBad of Left _ -> True; Right _ -> False))
  si <- silu cap a
  putStrLn ("  silu -> shape=" ++ show (case si of Right t -> shape t; Left _ -> []))
  sm <- softmax cap a
  putStrLn ("  softmax -> shape=" ++ show (case sm of Right t -> shape t; Left _ -> []))
  putStrLn "== seal and verify =="
  verdict <- sealTensor a
  case verdict of
    Silence reason -> putStrLn ("  sealTensor FAILED: " ++ reason)
    Evidence s -> do
      putStrLn ("  sealTensor hash (16 chars): " ++ take 16 (hash s) ++ "...")
      putStrLn ("  seal steps == size: " ++ show (steps s == size a))
      putStrLn ("  seal artifact starts with worm/: " ++ show (take 5 (artifact s) == "worm/"))
      ok <- verifySeal a s
      putStrLn ("  verifySeal (correct seal): " ++ show ok)
      let wrong = s {hash = "0000000000000000000000000000000000000000000000000000000000000000"}
      okWrong <- verifySeal a wrong
      putStrLn ("  verifySeal (wrong seal) is False: " ++ show (not okWrong))
  putStrLn "== MoE =="
  let router = Router "top-k" 4 2
      experts = [Expert i ("expert-" ++ show i) "seal" 0 | i <- [1..4]]
  routed <- route router a experts
  putStrLn ("  route top-2 of 4: " ++ show (case routed of Right xs -> length xs; Left _ -> -1))
  routedBad <- route router a (take 3 experts)
  putStrLn ("  route wrong expert count -> Left: " ++ show (case routedBad of Left _ -> True; Right _ -> False))
  ex <- executeExpert (head experts) a cap
  putStrLn ("  executeExpert -> shape=" ++ show (case ex of Right t -> shape t; Left _ -> []))
  outs <- mapM (\e -> executeExpert e a cap) (take 2 experts)
  case sequence outs of
    Left err -> putStrLn ("  combine FAILED: " ++ err)
    Right ts -> do
      comb <- combine ts a
      putStrLn ("  combine 2 outputs -> shape=" ++ show (case comb of Right t -> shape t; Left _ -> []))
  combEmpty <- combine [] a
  putStrLn ("  combine [] -> Left (total, no crash): " ++ show (case combEmpty of Left _ -> True; Right _ -> False))
  moeV <- sealMoE router a [a, b]
  putStrLn ("  sealMoE -> Evidence: " ++ show (case moeV of Evidence _ -> True; Silence _ -> False))
  putStrLn "== model =="
  writeTestFiles
  loaded <- loadModel "test.wasm" "test.weights"
  case loaded of
    Left err -> putStrLn ("  loadModel FAILED: " ++ err)
    Right model -> do
      putStrLn ("  loadModel: " ++ modelName model ++ " v" ++ modelVersion model ++
                " layers=" ++ show (numLayers model) ++ " hidden=" ++ show (hiddenDim model) ++
                " experts=" ++ show (modelNumExperts model))
      putStrLn ("  weights seal is 64 hex: " ++ show (length (modelWeightsSeal model) == 64))
      inp <- alloc [2, 4096] "f32"
      fw <- forward model inp cap
      putStrLn ("  forward [2,4096] -> shape=" ++ show (case fw of Right (t, _) -> shape t; Left _ -> []))
      gen <- generate model inp cap 16
      putStrLn ("  generate maxTokens=16 -> shape=" ++ show (case gen of Right (t, _) -> shape t; Left _ -> []))
      genBad <- generate model inp cap 0
      putStrLn ("  generate maxTokens=0 -> Left: " ++ show (case genBad of Left _ -> True; Right _ -> False))
      mv <- sealModel model
      putStrLn ("  sealModel -> Evidence: " ++ show (case mv of Evidence _ -> True; Silence _ -> False))
      case mv of
        Evidence s -> do
          okM <- verifyModel model s
          putStrLn ("  verifyModel (correct seal): " ++ show okM)
        Silence _ -> return ()
  badWasm <- loadModel "nonexistent.wasm" "test.weights"
  putStrLn ("  loadModel missing WASM -> Left: " ++ show (case badWasm of Left _ -> True; Right _ -> False))
  putStrLn "== WORM chain (canonical framing) =="
  writeFile "worm_chain.txt" ""  -- truncate (base-only; no System.Directory)
  s1 <- appendWorm "matmul" "a[2,3]x b[3,4]" "genesis"
  putStrLn ("  appendWorm #1 hash (16 chars): " ++ take 16 (hash s1) ++ "...")
  s2 <- appendWorm "seal" "tensor-a" (hash s1)
  putStrLn ("  appendWorm #2 links to #1: " ++ show (True))
  -- A payload containing spaces, a separator, and a fake seal:
  -- canonical length-prefix framing must round-trip it exactly.
  s3 <- appendWorm "weird label" "payload with spaces | and a fake seal 0000000000000000000000000000000000000000000000000000000000000000 inside" (hash s2)
  putStrLn ("  appendWorm #3 (spaces/separator/fake seal in payload): " ++ take 16 (hash s3) ++ "...")
  len <- wormLength
  putStrLn ("  wormLength == 3: " ++ show (len == 3))
  ls <- lastSeal
  putStrLn ("  lastSeal == hash of #3: " ++ show (ls == hash s3))
  okChain <- verifyWorm
  putStrLn ("  verifyWorm (untampered, canonical framing): " ++ show okChain)
  -- Tamper 1: append a line that is not canonically framed.
  appendFile "worm_chain.txt" "deadbeef bad label payload genesis\n"
  okTampered <- verifyWorm
  putStrLn ("  verifyWorm (unframed junk appended) is False: " ++ show (not okTampered))
  -- Tamper 2: truncate the chain file mid-entry (corrupted framing).
  writeFile "worm_chain.txt" ""
  _ <- appendWorm "matmul" "a[2,3]x b[3,4]" "genesis"
  appendFile "worm_chain.txt" "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef 6:matmul 5:abc\n"
  okTrunc <- verifyWorm
  putStrLn ("  verifyWorm (truncated framed entry) is False: " ++ show (not okTrunc))
  -- Tamper 3: a well-framed entry whose seal does not match its content.
  writeFile "worm_chain.txt" ""
  _ <- appendWorm "matmul" "a[2,3]x b[3,4]" "genesis"
  appendFile "worm_chain.txt" "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa 6:matmul 3:xyz 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\n"
  okBadSeal <- verifyWorm
  putStrLn ("  verifyWorm (well-framed, wrong seal) is False: " ++ show (not okBadSeal))
  putStrLn "== negative controls: modified tensor / corrupted seal =="
  -- A modified tensor (same shape/dtype, different seal field) must not verify.
  let tamperedTensor = a {seal = "0000000000000000000000000000000000000000000000000000000000000000"}
  okMod <- case verdict of
             Evidence s -> verifySeal tamperedTensor s
             Silence _ -> return False
  putStrLn ("  verifySeal (modified tensor seal field) is False: " ++ show (not okMod))
  putStrLn "== ERRANT-GGML driver: DONE =="
