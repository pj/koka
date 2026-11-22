/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/

/* IP addresses (IPv4 and IPv6) and networks in CIDR notation.

   ```
   val a = parse-ip("192.168.1.20").unjust
   val net = parse-cidr("192.168.0.0/16").unjust
   net.contains(a)                       // True
   parse-ip("2001:DB8:0:0:0:0:0:1").map(show)   // Just("2001:db8::1")
   ```

   Parsing is strict: IPv4 addresses have four decimal parts without leading
   zeros, and IPv6 addresses may end in an IPv4 address and use `::` once.
   IPv6 addresses are shown in their canonical form (RFC 5952). Zone indices
   (`fe80::1%eth0`) are not supported.
*/
module std/net/ip

import std/core/undiv

// An IPv4 or IPv6 address.
pub type ip-address
  // An IPv4 address as a 32-bit number.
  IPv4( value : int )
  // An IPv6 address as a 128-bit number.
  IPv6( value : int )

// A network: an address prefix of `prefix-len` bits (as in `10.0.0.0/8`).
pub value struct ip-network
  address : ip-address      // the first address of the network (host bits are zero)
  prefix-len : int

// The number of bits of the address (32 or 128).
pub fun bits( a : ip-address ) : int
  if a.is-ipv4 then 32 else 128

pub fun ip-address/(==)( a : ip-address, b : ip-address ) : bool
  a.is-ipv4 == b.is-ipv4 && a.value == b.value

// Order addresses: IPv4 before IPv6, then by value.
pub fun ip-address/cmp( a : ip-address, b : ip-address ) : order
  match (a, b)
    (IPv4, IPv6) -> Lt
    (IPv6, IPv4) -> Gt
    _ -> cmp(a.value, b.value)

// ----------------------------------------------------------------------------
// Parsing
// ----------------------------------------------------------------------------

// Parse an IPv4 or IPv6 address.
pub fun parse-ip( s : string ) : maybe<ip-address>
  if s.contains(":") then parse-ipv6(s).map(IPv6) else parse-ipv4(s).map(IPv4)

fun all-digits( s : string ) : bool
  !s.is-empty && s.list.all(is-digit)

fun parse-ipv4( s : string ) : maybe<int>
  val parts = s.split(".")
  if parts.length != 4 then Nothing
  else
    val nums = parts.map fn(p)
      if !p.all-digits || p.count > 3 || (p.count > 1 && p.starts-with("0").is-just) then -1
      else p.parse-int.default(-1)
    if nums.any(fn(n) n < 0 || n > 255) then Nothing
    else Just(nums.foldl(0, fn(acc, n) acc * 256 + n))

fun hex-group( s : string ) : maybe<int>
  if s.is-empty || s.count > 4 || !s.list.all(is-hex-digit) then Nothing
  else parse-int(s, hex = True)

// The 16-bit groups of a part of an IPv6 address (an IPv4 address at the end counts as two).
fun groups( s : string, last : bool ) : maybe<list<int>>
  if s.is-empty then Just([])
  else
    val parts = s.split(":")
    val n = parts.length
    val gs = parts.map-indexed fn(i, p)
      if last && i == n - 1 && p.contains(".") then
        parse-ipv4(p).map(fn(v) [v / 65536, v % 65536])
      else hex-group(p).map(fn(g) [g])
    if gs.any(is-nothing) then Nothing else Just(gs.flatmap(fn(g) g.default([])))

fun parse-ipv6( s : string ) : maybe<int>
  val halves = s.split("::")
  val parsed = match halves
    [whole] -> match groups(whole, True)
      Just(gs) | gs.length == 8 -> Just(gs)
      _ -> Nothing
    [head, tail] -> match (groups(head, False), groups(tail, True))
      (Just(hs), Just(ts)) | hs.length + ts.length <= 7 ->
        Just(hs ++ list(1, 8 - hs.length - ts.length).map(fn(_) 0) ++ ts)
      _ -> Nothing
    _ -> Nothing
  parsed.map(fn(gs) gs.foldl(0, fn(acc, g) acc * 65536 + g))

// Parse a network in CIDR notation (`192.168.0.0/16`, `2001:db8::/32`). A
// plain address is a network of one address. Host bits that are set are
// cleared (`10.1.2.3/8` is `10.0.0.0/8`).
pub fun parse-cidr( s : string ) : maybe<ip-network>
  match s.split("/")
    [a] -> parse-ip(a).map(fn(ip) Ip-network(ip, ip.bits))
    [a, p] -> match (parse-ip(a), if p.all-digits && p.count <= 3 then p.parse-int else Nothing)
      (Just(ip), Just(n)) | n <= ip.bits -> Just(network(ip, n))
      _ -> Nothing
    _ -> Nothing

// The network of `prefix-len` bits that contains `a`.
pub fun network( a : ip-address, prefix-len : int ) : ip-network
  val n = max(0, min(prefix-len, a.bits))
  val size = 2 ^ (a.bits - n)
  val v = (a.value / size) * size
  Ip-network(if a.is-ipv4 then IPv4(v) else IPv6(v), n)

// ----------------------------------------------------------------------------
// Showing
// ----------------------------------------------------------------------------

fun show-ipv4( v : int ) : string
  [v / 16777216, (v / 65536) % 256, (v / 256) % 256, v % 256].map(show).join(".")

// The canonical text of an address (RFC 5952 for IPv6: lower case, the
// longest run of two or more zero groups replaced by `::`, and IPv4-mapped
// addresses as `::ffff:1.2.3.4`).
pub fun ip-address/show( a : ip-address ) : string
  match a
    IPv4(v) -> show-ipv4(v)
    IPv6(v) ->
      if v / 4294967296 == 65535 then "::ffff:" ++ show-ipv4(v % 4294967296)
      else
        val gs = list(0, 7).map(fn(i) (v / 2 ^ (16 * (7 - i))) % 65536)
        // the longest run of zeros (the first one if several are as long)
        val (best-start, best-len) = longest-zero-run(gs)
        fun hex( g : int ) : string
          g.show-hex(use-capitals = False, pre = "")
        if best-len < 2 then gs.map(hex).join(":")
        else
          val head = gs.take(best-start).map(hex).join(":")
          val tail = gs.drop(best-start + best-len).map(hex).join(":")
          head ++ "::" ++ tail

// The start and length of the first longest run of zeros.
fun longest-zero-run( gs : list<int> ) : (int, int)
  fun go( xs : list<int>, i : int, best : (int, int), cur-start : int, cur-len : int ) : (int, int)
    match xs
      Nil -> best
      Cons(g, rest) ->
        if g == 0 then
          val (s1, l1) = if cur-len == 0 then (i, 1) else (cur-start, cur-len + 1)
          go(rest, i + 1, if l1 > best.snd then (s1, l1) else best, s1, l1)
        else go(rest, i + 1, best, -1, 0)
  go(gs, 0, (-1, 0), -1, 0)

pub fun ip-network/show( n : ip-network ) : string
  n.address.show ++ "/" ++ n.prefix-len.show

// ----------------------------------------------------------------------------
// Bytes
// ----------------------------------------------------------------------------

// The 4 (IPv4) or 16 (IPv6) bytes of an address, in network byte order.
pub fun ip-address/bytes( a : ip-address ) : bytes
  val n = a.bits / 8
  list(1, n).map(fn(k) (a.value / 2 ^ (8 * (n - k))) % 256).vector.bytes

// An address from its 4 or 16 bytes in network byte order.
pub fun ip-from-bytes( b : bytes ) : maybe<ip-address>
  val v = b.list.foldl(0, fn(acc, x) acc * 256 + x)
  match b.length
    4 -> Just(IPv4(v))
    16 -> Just(IPv6(v))
    _ -> Nothing

// ----------------------------------------------------------------------------
// Networks
// ----------------------------------------------------------------------------

// The number of addresses in a network.
pub fun size( n : ip-network ) : int
  2 ^ (n.address.bits - n.prefix-len)

// Does the network contain the address? (IPv4 networks contain no IPv6
// addresses and the other way around.)
pub fun contains( n : ip-network, a : ip-address ) : bool
  a.is-ipv4 == n.address.is-ipv4 && a.value >= n.address.value && a.value < n.address.value + n.size

// Is network `inner` part of network `outer`?
pub fun is-subnet( inner : ip-network, outer : ip-network ) : bool
  inner.prefix-len >= outer.prefix-len && outer.contains(inner.address)

// The last address of a network (the broadcast address of an IPv4 network).
pub fun last( n : ip-network ) : ip-address
  val v = n.address.value + n.size - 1
  if n.address.is-ipv4 then IPv4(v) else IPv6(v)

// The `i`-th address of a network (counting from 0), if it is in the network.
pub fun nth( n : ip-network, i : int ) : maybe<ip-address>
  if i < 0 || i >= n.size then Nothing
  else Just(if n.address.is-ipv4 then IPv4(n.address.value + i) else IPv6(n.address.value + i))

// The netmask of an IPv4 network (`255.255.255.0` for a `/24`); for IPv6
// networks the mask of the same shape.
pub fun netmask( n : ip-network ) : ip-address
  val bits = n.address.bits
  val v = 2 ^ bits - 2 ^ (bits - n.prefix-len)
  if n.address.is-ipv4 then IPv4(v) else IPv6(v)

pub fun ip-network/(==)( a : ip-network, b : ip-network ) : bool
  a.address == b.address && a.prefix-len == b.prefix-len

// ----------------------------------------------------------------------------
// Special addresses
// ----------------------------------------------------------------------------

fun in-any( a : ip-address, nets : list<string> ) : bool
  nets.any(fn(s) match parse-cidr(s) { Just(n) -> n.contains(a); Nothing -> False })

// The loopback address (`127.0.0.0/8`, `::1`).
pub fun is-loopback( a : ip-address ) : bool
  a.in-any(["127.0.0.0/8", "::1/128"])

// A private address (`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, and
// IPv6 unique local addresses `fc00::/7`).
pub fun is-private( a : ip-address ) : bool
  a.in-any(["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "fc00::/7"])

// A link-local address (`169.254.0.0/16`, `fe80::/10`).
pub fun is-link-local( a : ip-address ) : bool
  a.in-any(["169.254.0.0/16", "fe80::/10"])

// A multicast address (`224.0.0.0/4`, `ff00::/8`).
pub fun is-multicast( a : ip-address ) : bool
  a.in-any(["224.0.0.0/4", "ff00::/8"])

// The unspecified address (`0.0.0.0`, `::`).
pub fun is-unspecified( a : ip-address ) : bool
  a.value == 0

// The IPv4 address in an IPv4-mapped IPv6 address (`::ffff:1.2.3.4`).
pub fun ipv4-mapped( a : ip-address ) : maybe<ip-address>
  match a
    IPv6(v) | v / 4294967296 == 65535 -> Just(IPv4(v % 4294967296))
    _ -> Nothing
