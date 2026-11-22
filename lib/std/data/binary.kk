/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/

/* Reading and writing fixed-size numbers in bytes (binary packing).

   Integers of 8, 16, 32 and 64 bits, signed or unsigned, and IEEE 754
   floating point numbers of 32 and 64 bits, in big-endian (network) or
   little-endian byte order:

   ```
   val header = [uint16-bytes(0xCAFE), uint32-bytes(42, Little), float64-bytes(1.5)].join
   header.get-uint16(0)            // 0xCAFE
   header.get-uint32(2, Little)    // 42
   header.get-float64(6)           // 1.5
   ```

   The `get-` functions read at a byte offset and raise an `ExnRange`
   exception if the bytes are too short. The `-bytes` functions encode a
   number; integers out of range wrap around (they are taken modulo 2^bits^).
   A `:binary-reader` reads values one after another.
*/
module std/data/binary

import std/num/float64
import std/num/int64
import std/num/int32

extern import
  c  file "binary-inline.c"
  js file "binary-inline.js"

// Byte order.
pub type endian
  Big      // most significant byte first (network byte order)
  Little   // least significant byte first

pub fun endian/(==)( a : endian, b : endian ) : bool
  match (a, b)
    (Big, Big) -> True
    (Little, Little) -> True
    _ -> False

pub fun endian/show( e : endian ) : string
  match e
    Big -> "Big"
    Little -> "Little"

// ----------------------------------------------------------------------------
// Reading
// ----------------------------------------------------------------------------

// The unsigned integer in the `n` bytes at offset `i`.
fun get-unsigned( b : bytes, i : int, n : int, endian : endian ) : exn int
  if i < 0 || i + n > b.length then
    throw("binary: reading " ++ n.show ++ " bytes at offset " ++ i.show ++ " of " ++ b.length.show, ExnRange)
  val idx = if endian == Big then list(0, n - 1) else list(0, n - 1).reverse
  idx.foldl(0, fn(acc, k) acc * 256 + b.unsafe-index((i + k).ssize_t).int)

fun signed( x : int, bits : int ) : int
  if x >= 2 ^ (bits - 1) then x - 2 ^ bits else x

// The unsigned byte at offset `i`.
pub fun get-uint8( b : bytes, i : int ) : exn int
  get-unsigned(b, i, 1, Big)

// The signed byte at offset `i`.
pub fun get-int8( b : bytes, i : int ) : exn int
  get-unsigned(b, i, 1, Big).signed(8)

// The unsigned 16-bit integer at offset `i`.
pub fun get-uint16( b : bytes, i : int, endian : endian = Big ) : exn int
  get-unsigned(b, i, 2, endian)

// The signed 16-bit integer at offset `i`.
pub fun get-int16( b : bytes, i : int, endian : endian = Big ) : exn int
  get-unsigned(b, i, 2, endian).signed(16)

// The unsigned 32-bit integer at offset `i`.
pub fun get-uint32( b : bytes, i : int, endian : endian = Big ) : exn int
  get-unsigned(b, i, 4, endian)

// The signed 32-bit integer at offset `i`.
pub fun get-int32( b : bytes, i : int, endian : endian = Big ) : exn int
  get-unsigned(b, i, 4, endian).signed(32)

// The unsigned 64-bit integer at offset `i`.
pub fun get-uint64( b : bytes, i : int, endian : endian = Big ) : exn int
  get-unsigned(b, i, 8, endian)

// The signed 64-bit integer at offset `i`.
pub fun get-int64( b : bytes, i : int, endian : endian = Big ) : exn int
  get-unsigned(b, i, 8, endian).signed(64)

// The 32-bit IEEE 754 floating point number at offset `i`.
pub fun get-float32( b : bytes, i : int, endian : endian = Big ) : exn float64
  float32-from-bits(get-int32(b, i, endian).int32)

// The 64-bit IEEE 754 floating point number at offset `i`.
pub fun get-float64( b : bytes, i : int, endian : endian = Big ) : exn float64
  float64-from-bits(get-int64(b, i, endian).int64)

// ----------------------------------------------------------------------------
// Writing
// ----------------------------------------------------------------------------

// The `n` bytes of `x` modulo 2^8n^.
fun unsigned-bytes( x : int, n : int, endian : endian ) : bytes
  val m = 2 ^ (8 * n)
  val u = ((x % m) + m) % m
  val be = list(1, n).map(fn(k) (u / 2 ^ (8 * (n - k))) % 256)
  (if endian == Big then be else be.reverse).vector.bytes

// One byte (`x` modulo 256, so -1 gives 255).
pub fun uint8-bytes( x : int ) : bytes
  unsigned-bytes(x, 1, Big)

// One byte (`x` modulo 256); the same as `uint8-bytes`.
pub fun int8-bytes( x : int ) : bytes
  unsigned-bytes(x, 1, Big)

// Two bytes (`x` modulo 2^16^).
pub fun uint16-bytes( x : int, endian : endian = Big ) : bytes
  unsigned-bytes(x, 2, endian)

// Two bytes (`x` modulo 2^16^); the same as `uint16-bytes`.
pub fun int16-bytes( x : int, endian : endian = Big ) : bytes
  unsigned-bytes(x, 2, endian)

// Four bytes (`x` modulo 2^32^).
pub fun uint32-bytes( x : int, endian : endian = Big ) : bytes
  unsigned-bytes(x, 4, endian)

// Four bytes (`x` modulo 2^32^); the same as `uint32-bytes`.
pub fun int32-bytes( x : int, endian : endian = Big ) : bytes
  unsigned-bytes(x, 4, endian)

// Eight bytes (`x` modulo 2^64^).
pub fun uint64-bytes( x : int, endian : endian = Big ) : bytes
  unsigned-bytes(x, 8, endian)

// Eight bytes (`x` modulo 2^64^); the same as `uint64-bytes`.
pub fun int64-bytes( x : int, endian : endian = Big ) : bytes
  unsigned-bytes(x, 8, endian)

// The four bytes of `f` rounded to a 32-bit IEEE 754 float.
pub fun float32-bytes( f : float64, endian : endian = Big ) : bytes
  int32-bytes(float32-to-bits(f).int, endian)

// The eight bytes of `f` as a 64-bit IEEE 754 float.
pub fun float64-bytes( f : float64, endian : endian = Big ) : bytes
  int64-bytes(float64-to-bits(f).int, endian)

extern float32-to-bits( d : float64 ) : int32
  c  "kk_binary_float32_to_bits"
  js "_binary_float32_to_bits"

extern float32-from-bits( i : int32 ) : float64
  c  "kk_binary_float32_from_bits"
  js "_binary_float32_from_bits"

// ----------------------------------------------------------------------------
// Sequential reading
// ----------------------------------------------------------------------------

// Bytes with a read position, to read values one after another.
pub value struct binary-reader
  data : bytes
  pos : int = 0

// A reader at the start of `b`.
pub fun binary-reader( b : bytes ) : binary-reader
  Binary-reader(b, 0)

// The bytes after the read position.
pub fun remaining( r : binary-reader ) : bytes
  r.data.subbytes(r.pos)

// Has everything been read?
pub fun at-end( r : binary-reader ) : bool
  r.pos >= r.data.length

fun advance( r : binary-reader, n : int, x : a ) : (a, binary-reader)
  (x, r(pos = r.pos + n))

// Read `n` bytes.
pub fun read-bytes( r : binary-reader, n : int ) : exn (bytes, binary-reader)
  if n < 0 || r.pos + n > r.data.length then
    throw("binary: reading " ++ n.show ++ " bytes at offset " ++ r.pos.show ++ " of " ++ r.data.length.show, ExnRange)
  r.advance(n, r.data.subbytes(r.pos, n))

pub fun read-uint8( r : binary-reader ) : exn (int, binary-reader)
  r.advance(1, r.data.get-uint8(r.pos))
pub fun read-int8( r : binary-reader ) : exn (int, binary-reader)
  r.advance(1, r.data.get-int8(r.pos))
pub fun read-uint16( r : binary-reader, endian : endian = Big ) : exn (int, binary-reader)
  r.advance(2, r.data.get-uint16(r.pos, endian))
pub fun read-int16( r : binary-reader, endian : endian = Big ) : exn (int, binary-reader)
  r.advance(2, r.data.get-int16(r.pos, endian))
pub fun read-uint32( r : binary-reader, endian : endian = Big ) : exn (int, binary-reader)
  r.advance(4, r.data.get-uint32(r.pos, endian))
pub fun read-int32( r : binary-reader, endian : endian = Big ) : exn (int, binary-reader)
  r.advance(4, r.data.get-int32(r.pos, endian))
pub fun read-uint64( r : binary-reader, endian : endian = Big ) : exn (int, binary-reader)
  r.advance(8, r.data.get-uint64(r.pos, endian))
pub fun read-int64( r : binary-reader, endian : endian = Big ) : exn (int, binary-reader)
  r.advance(8, r.data.get-int64(r.pos, endian))
pub fun read-float32( r : binary-reader, endian : endian = Big ) : exn (float64, binary-reader)
  r.advance(4, r.data.get-float32(r.pos, endian))
pub fun read-float64( r : binary-reader, endian : endian = Big ) : exn (float64, binary-reader)
  r.advance(8, r.data.get-float64(r.pos, endian))
