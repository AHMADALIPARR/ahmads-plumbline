// JVM-MATH-001: derivative of Sovereign Math, AGPL-3.0-or-later.
// SNAPKITTYWEST-PROPRIETARY-2026-001; upstream attribution retained.
import java.math.BigInteger;

public final class EuclideanDivision {
    private EuclideanDivision() {}
    public record Pair(BigInteger q, BigInteger r) {}

    public static Pair divide(BigInteger n, BigInteger d) {
        if (d.signum() == 0) throw new ArithmeticException("zero divisor");
        BigInteger[] qr = n.divideAndRemainder(d);
        if (qr[1].signum() < 0) {
            qr[0] = qr[0].subtract(BigInteger.valueOf(d.signum()));
            qr[1] = qr[1].add(d.abs());
        }
        return new Pair(qr[0], qr[1]);
    }

    public static Pair divide(long n, long d) {
        return divide(BigInteger.valueOf(n), BigInteger.valueOf(d));
    }

    // Half-open bins [origin+i*width, origin+(i+1)*width).
    // All three inputs are in the same exact integer unit.
    // Out-of-range indices are preserved, not silently clipped.
    public static BigInteger bin(BigInteger value, BigInteger origin, BigInteger width) {
        if (width.signum() <= 0) throw new ArithmeticException("nonpositive bin width");
        return divide(value.subtract(origin), width).q();
    }
}
