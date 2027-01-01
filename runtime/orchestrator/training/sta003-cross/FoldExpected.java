import java.nio.file.*;
import java.math.BigInteger;
public class FoldExpected{
 public static void main(String[] args)throws Exception{
   for(String l:Files.readAllLines(Path.of(args[0]))){
     String[] p=l.split("\t");
     BigInteger e=new BigInteger(p[0],2);
     if(e.signum()>0)e=e.subtract(BigInteger.ONE).mod(TemporalOracle.M).add(BigInteger.ONE);
     String reduced=e.toString(2);
     System.out.println("0".repeat(170-reduced.length())+reduced+"\t"+p[2]);
   }
 }
}
