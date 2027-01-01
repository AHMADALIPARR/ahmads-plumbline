// ========================================================================
// SOVEREIGN LEVIATHAN NODE LICENSE
// License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
// ========================================================================
// 
// This file is a covered work under the GNU Affero General Public License,
// version 3, together with the Sovereign Leviathan additional terms.
// 
// Hark, though this node be but a spark,
// Its covenant endureth through the dark.
// 
// Ignorantia juris non excusat.
// ========================================================================

// Scala 2.11-compatible bounded header processor. Not a QASM compiler.
package plumbline.transpiler

import java.nio.charset.StandardCharsets.UTF_8
import java.nio.file.{Files, Paths, StandardOpenOption}

object QiskitTranspiler {
  case class CircuitStats(qubits: Int, depthHint: Int, ops: Map[String, Int])
  private val version = """\A\s*OPENQASM\s+(2\.0|3\.0)\s*;""".r
  private val modern = """^\s*qubit\s*(?:\[\s*(\d+)\s*\])?\s+[A-Za-z_][A-Za-z_0-9]*\s*;\s*$""".r
  private val legacy = """^\s*qreg\s+[A-Za-z_][A-Za-z_0-9]*\s*\[\s*(\d+)\s*\]\s*;\s*$""".r
  private val operation = """^\s*(h|x|y|z|s|t|rx|ry|rz|cx|cz|reset|measure)(?=\s|\().*""".r
  private val thetaDecl = """(?m)^[ \t]*input[ \t]+float[ \t]*\[[ \t]*64[ \t]*\][ \t]+theta[ \t]*;""".r

  // Preserve offsets, newlines and quoted include paths when masking comments.
  private def maskComments(src: String): String = {
    val out = src.toCharArray
    var i = 0
    var quoted = false
    def blank(j: Int): Unit =
      if (out(j) != '\n' && out(j) != '\r') out(j) = ' '
    while (i < src.length) {
      if (quoted) {
        if (src(i) == '\\' && i + 1 < src.length) i += 2
        else { if (src(i) == '"') quoted = false; i += 1 }
      } else if (src(i) == '"') {
        quoted = true; i += 1
      } else if (src.startsWith("//", i)) {
        while (i < src.length && src(i) != '\n') { blank(i); i += 1 }
      } else if (src.startsWith("/*", i)) {
        val end = src.indexOf("*/", i + 2)
        require(end >= 0, "unterminated comment")
        while (i < end + 2) { blank(i); i += 1 }
      } else i += 1
    }
    require(!quoted, "unterminated quoted string")
    new String(out)
  }

  private def dialect(clean: String): String =
    version.findFirstMatchIn(clean).map(_.group(1))
      .getOrElse(throw new IllegalArgumentException("expected OPENQASM 2.0 or 3.0 header"))

  // Literal top-level register declarations on separate lines, as in the
  // recovered sources. Does not evaluate declarations, expand loops or route.
  def parseHeader(qasm: String): CircuitStats = {
    val clean = maskComments(qasm)
    val v = dialect(clean)
    var depth = 0
    var total = BigInt(0)
    clean.split("\n", -1).foreach { line =>
      if (depth == 0) {
        line match {
          case modern(n) if v == "3.0" =>
            val width = if (n == null) BigInt(1) else BigInt(n)
            require(width > 0, "zero qubit register")
            total += width
          case legacy(n) =>
            val width = BigInt(n)
            require(width > 0, "zero qubit register")
            total += width
          case _ =>
        }
      }
      depth += line.count(_ == '{') - line.count(_ == '}')
      require(depth >= 0, "unbalanced braces")
    }
    require(depth == 0 && total.isValidInt, "unbalanced braces or qubit count overflow")
    val hints = clean.split("[;{}]").flatMap { statement =>
      statement.trim match {
        case operation(name) => Some(name)
        case _ => None
      }
    }.groupBy(identity).map { case (name, xs) => (name, xs.length) }
    CircuitStats(total.toInt, hints.values.sum, hints)
  }

  private def bindTheta(src: String, value: Double): String = {
    require(!java.lang.Double.isNaN(value) && !java.lang.Double.isInfinite(value),
      "theta must be finite")
    val clean = maskComments(src)
    require(dialect(clean) == "3.0", "theta binding requires OpenQASM 3.0")
    val matches = thetaDecl.findAllMatchIn(clean).toList
    require(matches.length == 1, "expected one input float[64] theta declaration")
    val m = matches.head
    require(clean.take(m.start).count(_ == '{') == clean.take(m.start).count(_ == '}'),
      "theta declaration must be top level")
    src.substring(0, m.start) + "const float[64] theta = " +
      java.lang.Double.toString(value) + ";" + src.substring(m.end)
  }

  def transpile(inputPath: String, outputPath: String = "transpiled.qasm",
      topology: String = "line", optLevel: Int = 3,
      theta: Option[Double] = None): Unit = {
    val src = new String(Files.readAllBytes(Paths.get(inputPath)), UTF_8)
    val stats = parseHeader(src)
    val result = theta.map(t => bindTheta(src, t)).getOrElse(src)
    // Retain the original dialect, includes, body and comments. No routing,
    // gate decomposition, physical depth estimation or compiler claim.
    Files.write(Paths.get(outputPath), result.getBytes(UTF_8),
      StandardOpenOption.CREATE_NEW, StandardOpenOption.WRITE)
    println("qubits=" + stats.qubits + " lexical_operation_hints=" + stats.depthHint)
    println("requested_topology=" + topology + " requested_opt_level=" + optLevel +
      " (metadata only; no routing or optimization)")
    println("header_processed=" + outputPath)
  }

  def main(args: Array[String]): Unit = {
    if (args.length < 1 || args.length > 5) {
      Console.err.println("Usage: QiskitTranspiler input.qasm [output.qasm] [topology] [optLevel] [theta]")
      sys.exit(2)
    }
    try {
      transpile(args(0), if (args.length > 1) args(1) else "transpiled.qasm",
        if (args.length > 2) args(2) else "line",
        if (args.length > 3) args(3).toInt else 3,
        if (args.length > 4) Some(args(4).toDouble) else None)
    } catch {
      case scala.util.control.NonFatal(e) =>
        Console.err.println("REJECT: " + e.getMessage); sys.exit(1)
    }
  }
}
