# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Independently check expected opcode name and first-use symbol index from
# fixed lowered XML fixtures. Not an assembler/evaluator.
BEGIN {OFS="\t"; n=0;split("PUSH_SYMBOL PUSH_INT DUP ADD SUB MUL POW NORMALIZE ASSERT_ZERO VERIFY_PROOF HALT",names," ");for(i=1;i<=11;i++)code[names[i]]=sprintf("%02x",i)}
{
 if(!($1 in code))exit 1
 operand=0
 if($1=="PUSH_SYMBOL"){
   if(NF!=2)exit 1
   if(!($2 in sym))sym[$2]=n++
   operand=sym[$2]
 }else if($1=="PUSH_INT"){if(NF!=2||$2!~/^-?[0-9]+$/)exit 1;operand=$2+0}
 else if(NF!=1)exit 1
 print image,FNR-1,code[$1],$1,operand
}
END {if(FNR==0)exit 1}
