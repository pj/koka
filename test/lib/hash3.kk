// MD5, SHA-384, SHA-512, SHA-3 and SHAKE at block boundaries; the expected
// output was computed with Python's hashlib and hmac.
import std/crypto/hash
import std/text/encoding

fun data( n : int ) : bytes
  list(0, n - 1).map(fn(i) (i * 31 + 7) % 256).vector.bytes

fun main()
  val lengths = [0, 3, 55, 56, 63, 64, 111, 112, 127, 128, 135, 136, 143, 144, 167, 168, 300]
  lengths.foreach fn(n)
    val d = data(n)
    println(n.show ++ " " ++ [d.md5, d.sha384, d.sha512, d.sha3(224), d.sha3, d.sha3(384), d.sha3(512),
                              d.shake128(40), d.shake256(80)].map(hex-encode).join(" "))
  println("abc".bytes.sha512.hex-encode)
  println("abc".bytes.sha3.hex-encode)
  println("".bytes.md5.hex-encode)
  println("".bytes.shake128(0).length)
  println(hmac-sha512("Jefe".bytes, "what do ya want for nothing?".bytes).hex-encode)
  println(hmac-sha384("Jefe".bytes, "what do ya want for nothing?".bytes).hex-encode)
  println(hmac-sha512(data(200), "long key".bytes).hex-encode)
