import std/data/binary
import std/num/float64
import std/num/int64

fun hex( b : bytes ) : string
  b.list.map(fn(x) x.show-hex(2, use-capitals = False, pre = "")).join(" ")

fun main()
  println(uint16-bytes(0xCAFE).hex)
  println(uint16-bytes(0xCAFE, Little).hex)
  println(int32-bytes(-2).hex)
  println(int64-bytes(-1, Little).hex)
  println(uint64-bytes(0x0102030405060708).hex)
  println(uint8-bytes(-1).hex ++ " / " ++ uint8-bytes(256).hex)
  println(float64-bytes(1.5).hex)
  println(float32-bytes(1.5).hex)
  println(float32-bytes(-0.1, Little).hex)
  val b = [uint16-bytes(0xCAFE), uint32-bytes(42, Little), float64-bytes(-2.25), int8-bytes(-128), int64-bytes(-9223372036854775808)].join
  println((b.get-uint16(0), b.get-uint32(2, Little), b.get-float64(6)))
  println((b.get-int8(14), b.get-uint8(14), b.get-int64(15)))
  println((b.get-int16(0), b.get-uint64(15), b.get-int32(2), b.get-int32(2, Little)))
  println(float32-bytes(0.1).get-float32(0).show)
  println(float64-bytes(nan).get-float64(0).is-nan)
  println(float64-bytes(neginf, Little).get-float64(0, Little))
  println(catch(fn(e) e.message, { b.get-uint32(20).show }))
  // sequential reading
  val r0 = binary-reader(b)
  val (magic, r1) = r0.read-uint16
  val (n, r2) = r1.read-uint32(Little)
  val (f, r3) = r2.read-float64
  val (rest, r4) = r3.read-bytes(9)
  println((magic, n, f, rest.length, r4.at-end))
  // round trips
  val ints = [0, 1, -1, 127, -128, 255, 32767, -32768, 65535, 2147483647, -2147483648, 4294967295]
  println(ints.all(fn(x) int64-bytes(x).get-int64(0) == x && int64-bytes(x, Little).get-int64(0, Little) == x))
  println([0.0, -0.0, 1.0e300, 5.0e-324, pi].all(fn(x) float64-bytes(x).get-float64(0).float64-to-bits.int == x.float64-to-bits.int))
