# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Exact comparisons of native local signatures. No CA execution here.
BEGIN{FS=OFS="\t"}
function pattern(n,   i,s){s="";for(i=0;i<5;i++){s=(n%2) s;n=int(n/2)}return s}
function difference(a,b,   i){for(i=1;i<=32;i++)if(substr(a,i,1)!=substr(b,i,1))return pattern(i-1);return "-"}
function eca(r){return "(eca " r ")"}
function comp(a,b){return "(compose " eca(a) " " eca(b) ")"}
function law(expr,d){printf "%s\t%s\t%s\n",expr,(d=="-"?"TRUE":"FALSE"),d > out "/laws.tsv"}
function pred1(name,a,d){law("(" name " " eca(a) ")",d)}
function pred2(name,a,b,d){law("(" name " " eca(a) " " eca(b) ")",d)}
function fail(msg){print msg > "/dev/stderr";bad=1;exit 1}
FILENAME==ARGV[1]{
 if(NF!=2||$1!~/^(0|[1-9][0-9]*)$/||$1>255||$2!~/^ctx-[a-f0-9]+$/||length($2)!=68||$1 in ids||$2 in rule)fail("invalid map")
 ids[$1]=$2;rule[$2]=$1;nm++;next
}
$1=="B"{
 if(NF!=3||!($2 in rule)||length($3)!=32||$3!~/^[01]+$/||rule[$2] in base)fail("invalid base signature")
 base[rule[$2]]=$3;nb++;next
}
$1=="C"{
 if(NF!=4||!($2 in rule)||!($3 in rule)||length($4)!=32||$4!~/^[01]+$/)fail("invalid composition signature")
 # Native output uses inner,outer; symbolic Compose uses outer,inner.
 a=rule[$3];b=rule[$2];if((a SUBSEP b) in sig)fail("duplicate composition")
 sig[a,b]=$4;nc++;next
}
{fail("unexpected signature row")}
END{
 if(bad)exit 1;if(nm!=256||nb!=256||nc!=65536)fail("incomplete signatures")
 identity="";for(i=0;i<32;i++)identity=identity (int(i/4)%2)
 for(a=0;a<256;a++){
  if(!(a in base)||("b" base[a]) in baseRule)fail("base signature collision")
  baseRule["b" base[a]]=a;print a,base[a] > out "/base.tsv"
 }
 for(a=0;a<256;a++)for(b=0;b<256;b++){
  if(!((a SUBSEP b) in sig))fail("missing composition entry")
  s=sig[a,b];if(!("b" s in representative)){representative["b" s]=a SUBSEP b;classes++}
  classCount["b" s]++;print a,b,s > out "/compositions.tsv"
 }
 for(s in classCount){if(classCount[s]>1)shared++;if(classCount[s]>largest)largest=classCount[s]}
 # Unary properties, exact over local signatures.
 for(a=0;a<256;a++){
  d=difference(base[a],identity);pred1("identity",a,d);if(d=="-")identities++
  d="-";for(k=2;k<=32;k++)if(substr(base[a],k,1)!=substr(base[a],1,1)){d="00000:" pattern(k-1);break}
  pred1("constant",a,d);if(d=="-")constants++
  d=difference(sig[a,a],base[a]);pred1("idempotent",a,d);if(d=="-")idempotents++
  d=difference(sig[a,a],identity);pred1("involution",a,d);if(d=="-")involutions++
 }
 # Canonical witnesses are the first differing five-bit neighborhood.
 for(a=0;a<256;a++)for(b=a+1;b<256;b++){
  d=difference(sig[a,b],sig[b,a]);pred2("commutes",a,b,d)
  print a,b,(d=="-"?"TRUE":"FALSE"),d > out "/commutativity.tsv"
  if(d=="-"){commuting++;comm[a,b]=1;comm[b,a]=1}else noncommuting++
 }
 for(a=0;a<256;a++)for(b=0;b<256;b++){
  d=difference(sig[a,b],base[a]);pred2("left-absorption",a,b,d);if(d=="-")left++
  d=difference(sig[a,b],base[b]);pred2("right-absorption",a,b,d);if(d=="-")right++
  split(representative["b" sig[a,b]],r,SUBSEP)
  law("(equivalent " comp(a,b) " " comp(r[1],r[2]) ")","-")
  print a,b,r[1],r[2],sig[a,b] > out "/equivalence.tsv"
 }
 for(a=0;a<256;a++)for(b=a;b<256;b++){
  d=difference(sig[a,b],identity);if(d=="-")d=difference(sig[b,a],identity)
  pred2("two-sided-inverse",a,b,d);if(d=="-")inverses++
 }
 # Deterministic clique partition, not a maximal-clique claim.
 for(a=0;a<256;a++){
  placed=0
  for(f=1;f<=families;f++){
   fits=1;for(j=1;j<=fsz[f];j++)if(!comm[a,member[f,j]]){fits=0;break}
   if(fits){member[f,++fsz[f]]=a;placed=1;break}
  }
  if(!placed){families++;fsz[families]=1;member[families,1]=a}
 }
 for(f=1;f<=families;f++){
  if(fsz[f]>1)nontrivial++;if(fsz[f]>maxfamily)maxfamily=fsz[f]
  for(j=1;j<=fsz[f];j++){
   for(k=j+1;k<=fsz[f];k++)if(!comm[member[f,j],member[f,k]])fail("invalid commuting family")
   print f,member[f,j] > out "/families.tsv"
  }
 }
 # Exact power recurrence within the original radius-one ECA domain.
 for(a=0;a<256;a++){
  for(k in seen)delete seen[k]
  current=a;seen[current]=1;step=1
  while(1){
   step++;s=sig[a,current]
   if(!("b" s in baseRule)){escapes++;print a,"LEAVES_RADIUS1",step,"-" > out "/powers.tsv";break}
   current=baseRule["b" s]
   if(current in seen){closed++;print a,"CLOSED",seen[current],step-seen[current] > out "/powers.tsv";break}
   seen[current]=step;if(step>257)fail("power recurrence bound")
  }
 }
 printf "BASE_RULES\t%d\nORDERED_COMPOSITION_SIGNATURES\t%d\nLOCAL_COMPOSITION_EVALUATIONS\t%d\nDISTINCT_UNORDERED_PAIRS\t%d\nCOMMUTING_PAIRS\t%d\nNONCOMMUTING_PAIRS\t%d\nIDENTITY_OPERATORS\t%d\nCONSTANT_OPERATORS\t%d\nIDEMPOTENT_OPERATORS\t%d\nINVOLUTIONS\t%d\nTWO_SIDED_INVERSE_PAIRS_INCLUDING_SELF\t%d\nLEFT_ABSORPTION\t%d\nRIGHT_ABSORPTION\t%d\nCOMPOSITION_EQUIVALENCE_CLASSES\t%d\nNON_SINGLETON_CLASSES\t%d\nLARGEST_CLASS\t%d\nCOMMUTING_CLIQUE_PARTITION_FAMILIES\t%d\nNONTRIVIAL_FAMILIES\t%d\nLARGEST_FAMILY\t%d\nPOWER_CLOSED_IN_RADIUS1\t%d\nPOWERS_LEAVE_RADIUS1\t%d\n",nb,nc,nc*32,commuting+noncommuting,commuting,noncommuting,identities,constants,idempotents,involutions,inverses,left,right,classes,shared,largest,families,nontrivial,maxfamily,closed,escapes > out "/algebra-counts.tsv"
}
