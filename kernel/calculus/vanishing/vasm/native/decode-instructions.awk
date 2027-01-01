# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Inspection only of exactly nine-byte records emitted by the original writer.
# Signed decoding uses complement magnitude, not imprecise 2^64 arithmetic.
function hex(s){return 16*(index(digits,substr(s,1,1))-1)+index(digits,substr(s,2,1))-1}
BEGIN {OFS="\t"; digits="0123456789abcdef"; split("PUSH_SYMBOL PUSH_INT DUP ADD SUB MUL POW NORMALIZE ASSERT_ZERO VERIFY_PROOF HALT",name," ")}
{
 if(NF!=9)exit 1
 for(i=1;i<=NF;i++)if($i!~/^[0-9a-f][0-9a-f]$/)exit 1
 code=hex($1); if(code<1||code>11)exit 1
 negative=hex($9)>=128; value=0
 for(i=9;i>=2;i--){
  byte=hex($i);if(negative)byte=255-byte
  value=256*value+byte
  if(value>1000000)exit 1
 }
 if(negative)value=-(value+1)
 if(code!=1&&code!=2&&value!=0)exit 1
 if(code==1&&value<0)exit 1
 h=$1;for(i=2;i<=9;i++)h=h $i
 print image,FNR-1,$1,name[code],sprintf("%.0f",value),h
}
END {if(FNR==0)exit 1}
