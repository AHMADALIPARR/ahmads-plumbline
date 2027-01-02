# Independent plan/admission/budget replay for each lane.
BEGIN{FS=OFS="\t";budget=200000}
FILENAME==ARGV[1]{prior[$2 FS $3]=1;next}
FILENAME==ARGV[2]{k=$1 FS $2 FS $3; if(k in cost)exit 1;cost[k]=$4;keys[$1,++count[$1]]=$2 FS $3;next}
FILENAME==ARGV[3]{k=$1 FS $2; if(k in admitted)exit 1;admitted[k]=$3 FS $4;next}
FILENAME==ARGV[4]{if($1 in chosen)exit 1;chosen[$1]=$2 FS $3;label[$1]=$4 FS $5;next}
FILENAME==ARGV[5]{ep=$1;if(ep!=epochs++||$3!=budget)exit 1;n=0;for(i=1;i<=count[ep];i++){k=keys[ep,i];if((k in admitted)&&!(k in used)&&cost[ep FS k]<=budget)n++}if(n!=$5)exit 1;if($2=="ABSTAIN"){if(n!=0||ep in chosen)exit 1;before=budget;budget+=10000;if(budget>200000)budget=200000;refill+=budget-before;abstained++}else if($2=="SELECT"){k=chosen[ep];if(n==0||!(k in admitted)||k in used||!(ep FS k in cost)||cost[ep FS k]>budget||admitted[k]!=label[ep])exit 1;budget-=cost[ep FS k];spent+=cost[ep FS k];used[k]=1;selected++;if(k in prior)redundant++;else unique++}else exit 1;if($4!=budget)exit 1;next}
END{if(epochs!=48||selected+abstained!=48||budget<0||budget>200000||budget!=200000+refill-spent)exit 1;printf "%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\n",lane,selected,unique,redundant,abstained,spent,refill,budget,epochs}
