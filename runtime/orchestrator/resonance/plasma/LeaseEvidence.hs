-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import Control.Monad (unless)
import Data.Char (ord)
import Data.Word (Word32,Word64)
import DeedValidator
import OmegaSeal (encodeField)
import Sha256 (sha256Hex,readFileBytes)
import System.Environment (getArgs)
import System.Exit (ExitCode(..),exitWith)
import Text.Read (readMaybe)

num :: (Read a,Show a,Integral a) => String -> Maybe a
num s = do n <- readMaybe s; if n >= 0 && show n == s then Just n else Nothing
hex :: Int -> String -> Bool
hex n s = length s == n*2 && all (`elem` "0123456789abcdef") s
split :: String -> [String]
split "-" = []
split s = case break (==',') s of
  (a,[]) -> [a]
  (a,_:b) -> a:split b

main :: IO ()
main = do
  args <- getArgs
  case args of
    [file,pin,registry,idS,epS,workerS,nowS,leaseS,scope,a,trS,expiration,st,esc,allow,restrict,seal,anchor,out,wire] -> do
      let numbers = (num idS :: Maybe Integer,num epS :: Maybe Integer,num workerS :: Maybe Integer,
                     num nowS :: Maybe Word64,num leaseS :: Maybe Word64,num trS :: Maybe Word32,
                     num expiration :: Maybe Word64)
      case numbers of
        (Just serial,Just ep,Just worker,Just now,Just lease,Just tr,Just ex)
          | serial>0 && serial<=2147483647 && ep>0 && ep<=2147483647 && worker<32 &&
            hex 32 pin && hex 32 registry && hex 96 scope && hex 32 anchor && length seal==64 -> do
            bs <- readFileBytes file
            case parsePolicy bs pin of
              Nothing -> exitWith (ExitFailure 1)
              Just p -> do
                let d=Deed a tr ex st esc (split allow) (split restrict)
                    checks=map (authorize p d now seal (Just anchor)) ["compute","memory","verify"]
                    admitted=and checks && now<lease && lease<=ex
                unless admitted (exitWith (ExitFailure 1))
                let payload=unlines ["PLASMA-LEASE-1",registry,idS,epS,workerS,leaseS,pin,anchor,scope]
                    digest=sha256Hex (map ord payload)
                    bit b=if b then "1" else "0"
                    receipt=concatMap encodeField ["PLUMBLINE-004A",idS,epS,digest,bit (and (take 2 checks)),bit (last checks),bit admitted]
                writeFile out payload
                writeFile wire receipt
        _ -> exitWith (ExitFailure 2)
    -- Trusted synthetic fixture creation only, never an authority decision.
    ["fixture",a,st,allow,restrict] -> do
      let d=Deed a 1000000 200 st "council" (split allow) (split restrict)
      case deedDigest d of
        Nothing -> exitWith (ExitFailure 2)
        Just h -> putStrLn (unwords [a,"1000000","200",st,"council",allow,restrict,h,h])
    _ -> exitWith (ExitFailure 2)
