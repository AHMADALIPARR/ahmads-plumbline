function abs(x){return x<0?-x:x}
NR==FNR{for(i=1;i<=NF;i++)ref[FNR,i]=$i;count=FNR;next}
{
 if($1=="R"){
   if(NF!=4 || $2!=ref[FNR,2] || $3!=ref[FNR,3] || $4!=ref[FNR,4])exit 1;
   rng++;
 }else if($1=="S"){
   if(NF!=7)exit 1;
   for(i=1;i<=5;i++)if($i!=ref[FNR,i])exit 1;
   for(i=6;i<=7;i++){
     d=abs($i-ref[FNR,i]);if(d>1e-12)exit 1;if(d>max)max=d;
   }
   amps++;
 }else exit 1;
}
END{if(FNR!=count||rng!=1024||amps!=392)exit 1;printf "rng_exact=%d\nstate_amplitude_pairs=%d\nmax_amplitude_error=%.17g\n",rng,amps,max}
