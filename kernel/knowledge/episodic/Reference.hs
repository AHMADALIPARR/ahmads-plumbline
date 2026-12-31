-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import Control.Monad (forM_)
import Data.Char (ord)
import Data.Ratio (numerator,denominator,(%))
import OmegaSeal (encodeField)
import Sha256 (sha256Hex)
import System.Environment (getArgs)
import System.Exit (die)
import Data.List (intercalate)
data Datum = S String | R Rational | L [Datum]
rat :: Rational -> String
rat x=show(numerator x)++"/"++show(denominator x)
encode :: Datum -> String
encode (S x)="S"++encodeField x
encode (R x)="R"++encodeField(rat x)
encode (L xs)="L"++encodeField(show(length xs))++concatMap encode xs
payload :: String
payload=concatMap encodeField ["PLUMBLINE-EPISODE-1","sealed-decision","verified generation",
  encode (L [L [L [S "kind",S "native"],L [S "result",S "approved"]]]),
  rat (9%10),"worker-a","compute","approved","0",encode(L [L [S "epoch",R 1],L [S "lane",S "plasma"]])]
main :: IO ()
main=do
  args<-getArgs
  case args of
    ["decay"]->forM_ [0..100::Integer] $ \i->forM_ [0,900..86400::Integer] $ \s->
      putStrLn(intercalate "\t" [rat(i%100),show s,rat(max 0 (i%100-s%72000))])
    ["emit",out,wire]->do
      let digest=sha256Hex(map ord payload)
      -- Independent exact fixture validity and canonical content binding.
          trust=9%10::Rational
          valid=trust>=0 && trust<=1
          retain=trust>=7%10
          bit b=if b then "1" else "0"
      if valid && retain then do
        writeFile out payload
        writeFile wire (concatMap encodeField ["PLUMBLINE-004A","1","1",digest,bit valid,bit retain,bit(valid&&retain)])
      else die "invalid fixture"
    _->die "decay | emit PAYLOAD WIRE"
