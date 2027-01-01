import java.io.*;
import java.math.BigInteger;
import java.nio.file.*;
public class JvmBench {
  static String eval(String bits,String seed,boolean folded){
    if (!bits.matches("[01]{1,4096}")||!seed.matches("[01]{1021}"))throw new IllegalArgumentException("input");
    var e=new BigInteger(bits,2);
    var s=new BigInteger(new StringBuilder(seed).reverse().toString(),2);
    if(folded&&e.signum()>0)e=e.subtract(BigInteger.ONE).mod(TemporalOracle.M).add(BigInteger.ONE);
    int k=1;
    for(int i=0;i<e.bitLength();i++){
      if(e.testBit(i))s=TemporalOracle.rotate(s,k).xor(TemporalOracle.rotate(s,TemporalOracle.N-k));
      k=(2*k)%TemporalOracle.N;
    }
    var out=new StringBuilder();
    for(int i=0;i<TemporalOracle.N;i++)out.append(s.testBit(i)?'1':'0');
    return out.toString();
  }
  public static void main(String[] a)throws Exception{
    boolean folded=a[2].equals("folded");
    if(!folded&&!a[2].equals("direct"))throw new IllegalArgumentException("mode");
    try(var out=Files.newBufferedWriter(Path.of(a[1]))){
      for(int trial=0;trial<=5;trial++){
        try(var input=Files.newBufferedReader(Path.of(a[0]))){
          long start=System.nanoTime();
          for(int k=0;k<8;k++){
            out.write(eval(input.readLine(),input.readLine(),folded));out.newLine();
          }
          out.flush();
          long elapsed=System.nanoTime()-start;
          if(trial>0)System.out.println(trial+"\t"+elapsed);
        }
      }
    }
  }
}
