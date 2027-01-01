import java.io.*;import java.math.*;import java.nio.charset.StandardCharsets;import java.nio.file.*;import java.util.*;
public class Replay {
 static final BigInteger M=BigInteger.ONE.shiftLeft(170).subtract(BigInteger.ONE);
 static final int N=1021;
 static String run(String input,String...cmd)throws Exception{
   var p=new ProcessBuilder(cmd).redirectError(ProcessBuilder.Redirect.INHERIT).start();
   try(var w=p.getOutputStream()){w.write(input.getBytes(StandardCharsets.US_ASCII));}
   String s=new String(p.getInputStream().readAllBytes(),StandardCharsets.US_ASCII).strip();
   if(p.waitFor()!=0||!s.matches("[01]{1021}"))throw new Exception("bad process "+Arrays.toString(cmd));
   return s;
 }
 static String sequential(int t,String seed){char[] a=seed.toCharArray();for(int k=0;k<t;k++){char[] b=new char[N];for(int i=0;i<N;i++)b[i]=a[(i+N-1)%N]==a[(i+1)%N]?'0':'1';a=b;}return new String(a);}
 public static void main(String[] args)throws Exception{
   var rng=new Random(20270101L);
   var e=new ArrayList<BigInteger>(List.of(BigInteger.ZERO,BigInteger.ONE,BigInteger.TWO,BigInteger.valueOf(3),BigInteger.valueOf(512),M.subtract(BigInteger.ONE),M,M.add(BigInteger.ONE),M.shiftLeft(1),BigInteger.ONE.shiftLeft(50),BigInteger.ONE.shiftLeft(4095),BigInteger.ONE.shiftLeft(4096).subtract(BigInteger.ONE)));
   for(int l:new int[]{170,171,512,1024,2048,4096})for(int j=0;j<2;j++)e.add(new BigInteger(l,rng).setBit(l-1));
   String[] seeds={"1"+"0".repeat(N-1),"1".repeat(N),rng.ints(N,0,2).collect(StringBuilder::new,(b,v)->b.append(v),StringBuilder::append).toString()};
   int cases=0,seq=0;var lines=new ArrayList<String>();lines.add("case\tbits\tweight\tseed\tfortran_O0_O3\tjava_direct_reduced\tsequential");
   for(var exponent:e)for(int si=0;si<seeds.length;si++){
     String input=exponent.toString(2)+"\n"+seeds[si]+"\n";
     String a=run(input,"./temporal-O0"),b=run(input,"./temporal-O3"),c=run(input,"java","TemporalOracle"),d=run(input,"java","TemporalOracle","reduce");
     if(!a.equals(b)||!a.equals(c)||!a.equals(d))throw new Exception("MISMATCH "+cases);
     boolean bounded=exponent.compareTo(BigInteger.valueOf(512))<=0;
     if(bounded){if(!a.equals(sequential(exponent.intValueExact(),seeds[si])))throw new Exception("sequential mismatch");seq++;}
     lines.add((++cases)+"\t"+exponent.bitLength()+"\t"+exponent.bitCount()+"\t"+si+"\tPASS\tPASS\t"+(bounded?"PASS":"NOT_RUN"));
   }
   Files.write(Path.of("results.tsv"),lines);
   System.out.println("CASES="+cases+" FORTRAN_O0_O3_JVM_DIRECT_REDUCED="+cases+"/"+cases+" SEQUENTIAL="+seq+"/"+seq+" CELLS="+(cases*N));
 }
}
