/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/

/* Binary-to-text encodings: base64, hexadecimal, and percent (URL)
   encoding; and HTML escaping (`html-escape`, `html-unescape`).

   Encoders take `:bytes` (use `s.bytes` to encode a `:string` as UTF-8) and
   return a `:string`. Decoders return `Nothing` on malformed input.

   ```
   "hello".bytes.base64-encode              // "aGVsbG8="
   "aGVsbG8=".base64-decode.map(string)     // Just("hello")
   "a b&c".percent-encode                   // "a%20b%26c"
   ```
*/
module std/text/encoding

import std/core/undiv

// ----------------------------------------------------------------------------
// Base64 (RFC 4648)
// ----------------------------------------------------------------------------

fun b64-char( i : int, url-safe : bool ) : char
  if i < 26 then (i + 65).char
  elif i < 52 then (i - 26 + 97).char
  elif i < 62 then (i - 52 + 48).char
  elif i == 62 then (if url-safe then '-' else '+')
  else (if url-safe then '_' else '/')

fun b64-value( c : char ) : int
  if c >= 'A' && c <= 'Z' then c.int - 65
  elif c >= 'a' && c <= 'z' then c.int - 97 + 26
  elif c >= '0' && c <= '9' then c.int - 48 + 52
  elif c == '+' || c == '-' then 62
  elif c == '/' || c == '_' then 63
  else -1

inline fun byte-at( b : bytes, i : int ) : int
  b.unsafe-index(i.ssize_t).int

// Encode bytes as base64. Use `url-safe=True` for the URL and filename safe
// alphabet (`-` and `_` instead of `+` and `/`), and `pad=False` to omit
// trailing `=` padding.
pub fun base64-encode( b : bytes, url-safe : bool = False, pad : bool = True ) : string
  val n = b.length
  var acc := Nil
  val groups = n / 3
  for(0, groups - 1) fn(g)
    val i = 3*g
    val v = b.byte-at(i) * 65536 + b.byte-at(i+1) * 256 + b.byte-at(i+2)
    acc := Cons((v % 64).b64-char(url-safe), Cons((v / 64 % 64).b64-char(url-safe),
           Cons((v / 4096 % 64).b64-char(url-safe), Cons((v / 262144).b64-char(url-safe), acc))))
  val i = 3*groups
  val rem = n - i
  if rem == 1 then
    val v = b.byte-at(i) * 65536
    acc := Cons((v / 4096 % 64).b64-char(url-safe), Cons((v / 262144).b64-char(url-safe), acc))
    if pad then acc := Cons('=', Cons('=', acc))
  elif rem == 2 then
    val v = b.byte-at(i) * 65536 + b.byte-at(i+1) * 256
    acc := Cons((v / 64 % 64).b64-char(url-safe), Cons((v / 4096 % 64).b64-char(url-safe), Cons((v / 262144).b64-char(url-safe), acc)))
    if pad then acc := Cons('=', acc)
  acc.reverse.string

// Decode a base64 string. Both the standard and the URL-safe alphabet are
// accepted, padding is optional, and whitespace is ignored.
pub fun base64-decode( s : string ) : maybe<bytes>
  val cs = s.list.filter(fn(c) !c.is-white && c != '=')
  val vals = cs.map(b64-value)
  if vals.any(fn(v) v < 0) then return Nothing
  val n = vals.length
  if n % 4 == 1 then return Nothing
  Just(b64-groups(vals).vector.bytes)

fun b64-groups( xs : list<int> ) : list<int>
  match xs
    Cons(a, Cons(b, Cons(c, Cons(d, rest)))) ->
      val v = ((a * 64 + b) * 64 + c) * 64 + d
      Cons(v / 65536, Cons(v / 256 % 256, Cons(v % 256, b64-groups(rest))))
    Cons(a, Cons(b, Cons(c, Nil))) ->
      val v = ((a * 64 + b) * 64 + c) * 64
      [v / 65536, v / 256 % 256]
    Cons(a, Cons(b, Nil)) ->
      [(a * 64 + b) * 4096 / 65536]
    _ -> Nil

// ----------------------------------------------------------------------------
// Hexadecimal
// ----------------------------------------------------------------------------

fun hex-char( i : int, upper : bool ) : char
  if i < 10 then (i + 48).char
  elif upper then (i - 10 + 65).char
  else (i - 10 + 97).char

fun hex-value( c : char ) : int
  if c >= '0' && c <= '9' then c.int - 48
  elif c >= 'a' && c <= 'f' then c.int - 97 + 10
  elif c >= 'A' && c <= 'F' then c.int - 65 + 10
  else -1

// Encode bytes as a hexadecimal string (two digits per byte).
pub fun hex-encode( b : bytes, upper : bool = False ) : string
  var acc := Nil
  b.foreach fn(x)
    acc := Cons((x % 16).hex-char(upper), Cons((x / 16).hex-char(upper), acc))
  acc.reverse.string

// Decode a hexadecimal string (case insensitive; whitespace is ignored).
pub fun hex-decode( s : string ) : maybe<bytes>
  val vals = s.list.filter(fn(c) !c.is-white).map(hex-value)
  if vals.any(fn(v) v < 0) || vals.length.is-odd then return Nothing
  Just(hex-pairs(vals).vector.bytes)

fun hex-pairs( xs : list<int> ) : list<int>
  match xs
    Cons(hi, Cons(lo, rest)) -> Cons(hi * 16 + lo, hex-pairs(rest))
    _ -> Nil

// ----------------------------------------------------------------------------
// Percent encoding (RFC 3986)
// ----------------------------------------------------------------------------

fun is-unreserved( x : int ) : bool
  (x >= 65 && x <= 90) || (x >= 97 && x <= 122) || (x >= 48 && x <= 57) ||
  x == 45 || x == 46 || x == 95 || x == 126   // - . _ ~

// Percent-encode a string (as UTF-8). All characters except the RFC 3986
// unreserved characters (`A-Z a-z 0-9 - . _ ~`) and the characters in `safe`
// are encoded. Use `safe="/"` to encode a URL path.
pub fun percent-encode( s : string, safe : string = "" ) : string
  val safe-bytes = safe.bytes.list
  var acc := Nil
  s.bytes.foreach fn(x)
    if x.is-unreserved || safe-bytes.any(fn(y) x == y) then acc := Cons(x.char, acc)
    else acc := Cons((x % 16).hex-char(True), Cons((x / 16).hex-char(True), Cons('%', acc)))
  acc.reverse.string

// Decode a percent-encoded string. If `plus-as-space` is `True`, `+` decodes
// to a space (as in `application/x-www-form-urlencoded`).
pub fun percent-decode( s : string, plus-as-space : bool = False ) : maybe<string>
  match pct-bytes(s.bytes.list, plus-as-space)
    Just(xs) -> Just(xs.vector.bytes.string)
    Nothing -> Nothing

fun pct-bytes( xs : list<int>, plus-as-space : bool ) : maybe<list<int>>
  match xs
    Nil -> Just(Nil)
    Cons(37, Cons(h, Cons(l, rest))) ->   // '%'
      val hi = h.char.hex-value
      val lo = l.char.hex-value
      if hi < 0 || lo < 0 then Nothing
      else pct-bytes(rest, plus-as-space).map(fn(r) Cons(hi * 16 + lo, r))
    Cons(37, _) -> Nothing
    Cons(43, rest) | plus-as-space -> pct-bytes(rest, plus-as-space).map(fn(r) Cons(32, r))
    Cons(x, rest) -> pct-bytes(rest, plus-as-space).map(fn(r) Cons(x, r))

// ----------------------------------------------------------------------------
// HTML
// ----------------------------------------------------------------------------

// Escape a string for HTML text or attribute values: `&`, `<` and `>`, and
// with `quotes = True` (the default) also `"` and `'`, are replaced by
// character references.
//
// `html-escape("<a href='x'>Tom & Jerry</a>") == "&lt;a href=&#39;x&#39;&gt;Tom &amp; Jerry&lt;/a&gt;"`
pub fun html-escape( s : string, quotes : bool = True ) : string
  s.list.map(fn(c)
    match c
      '&' -> "&amp;"
      '<' -> "&lt;"
      '>' -> "&gt;"
      '"' | quotes -> "&quot;"
      '\'' | quotes -> "&#39;"
      _ -> c.string
  ).join

// Replace HTML character references by the characters they stand for:
// numeric references (`&#233;`, `&#xE9;`) and the named references of
// HTML 4 (such as `&eacute;`, `&nbsp;`, `&euro;`) plus `&apos;`. References
// must end with `;`; unknown ones are kept as they are. A numeric reference
// to 0, a surrogate, or a code point above U+10FFFF becomes U+FFFD.
pub fun html-unescape( s : string ) : string
  fun go( cs : list<char>, acc : list<char> ) : list<char>
    match cs
      Nil -> acc.reverse
      Cons('&', rest) -> match char-reference(rest)
        Just((c, after)) -> go(pretend-decreasing(after), Cons(c, acc))
        Nothing -> go(rest, Cons('&', acc))
      Cons(c, rest) -> go(rest, Cons(c, acc))
  go(s.list, []).string

// The reference after a `&`: the character and the rest after the `;`.
fun char-reference( cs : list<char> ) : maybe<(char, list<char>)>
  val name = cs.take(33).take-while(fn(c) c != ';')
  val after = cs.drop(name.length + 1)
  if name.length >= 33 || cs.drop(name.length).head != Just(';') || name.is-nil then Nothing
  else match name
    Cons('#', Cons(x, digits)) | x == 'x' || x == 'X' -> numeric-reference(digits, 16).map(fn(c) (c, after))
    Cons('#', digits) -> numeric-reference(digits, 10).map(fn(c) (c, after))
    _ ->
      val key = name.string
      match html-entities.binary-search-by(fn((n, _)) cmp(n, key))
        Just(i) -> match html-entities.at(i)
          Just((_, cp)) -> Just((cp.char, after))
          Nothing -> Nothing
        Nothing -> Nothing

fun numeric-reference( digits : list<char>, base : int ) : maybe<char>
  if digits.is-nil || digits.length > 8 then Nothing
  else
    val values = digits.map(fn(c) if base == 16 then c.hex-value elif c >= '0' && c <= '9' then c.int - 48 else -1)
    if values.any(fn(v) v < 0 || v >= base) then Nothing
    else
      val n = values.foldl(0, fn(acc, v) acc * base + v)
      Just(if n == 0 || n > 0x10FFFF || (n >= 0xD800 && n <= 0xDFFF) then '�' else n.char)

// The named character references of HTML 4 (and `apos`), sorted by name.
val html-entities : vector<(string,int)> = [
  ("AElig",198), ("Aacute",193), ("Acirc",194), ("Agrave",192), ("Alpha",913), ("Aring",197), ("Atilde",195), ("Auml",196),
  ("Beta",914), ("Ccedil",199), ("Chi",935), ("Dagger",8225), ("Delta",916), ("ETH",208), ("Eacute",201), ("Ecirc",202),
  ("Egrave",200), ("Epsilon",917), ("Eta",919), ("Euml",203), ("Gamma",915), ("Iacute",205), ("Icirc",206), ("Igrave",204),
  ("Iota",921), ("Iuml",207), ("Kappa",922), ("Lambda",923), ("Mu",924), ("Ntilde",209), ("Nu",925), ("OElig",338),
  ("Oacute",211), ("Ocirc",212), ("Ograve",210), ("Omega",937), ("Omicron",927), ("Oslash",216), ("Otilde",213), ("Ouml",214),
  ("Phi",934), ("Pi",928), ("Prime",8243), ("Psi",936), ("Rho",929), ("Scaron",352), ("Sigma",931), ("THORN",222),
  ("Tau",932), ("Theta",920), ("Uacute",218), ("Ucirc",219), ("Ugrave",217), ("Upsilon",933), ("Uuml",220), ("Xi",926),
  ("Yacute",221), ("Yuml",376), ("Zeta",918), ("aacute",225), ("acirc",226), ("acute",180), ("aelig",230), ("agrave",224),
  ("alefsym",8501), ("alpha",945), ("amp",38), ("and",8743), ("ang",8736), ("apos",39), ("aring",229), ("asymp",8776),
  ("atilde",227), ("auml",228), ("bdquo",8222), ("beta",946), ("brvbar",166), ("bull",8226), ("cap",8745), ("ccedil",231),
  ("cedil",184), ("cent",162), ("chi",967), ("circ",710), ("clubs",9827), ("cong",8773), ("copy",169), ("crarr",8629),
  ("cup",8746), ("curren",164), ("dArr",8659), ("dagger",8224), ("darr",8595), ("deg",176), ("delta",948), ("diams",9830),
  ("divide",247), ("eacute",233), ("ecirc",234), ("egrave",232), ("empty",8709), ("emsp",8195), ("ensp",8194), ("epsilon",949),
  ("equiv",8801), ("eta",951), ("eth",240), ("euml",235), ("euro",8364), ("exist",8707), ("fnof",402), ("forall",8704),
  ("frac12",189), ("frac14",188), ("frac34",190), ("frasl",8260), ("gamma",947), ("ge",8805), ("gt",62), ("hArr",8660),
  ("harr",8596), ("hearts",9829), ("hellip",8230), ("iacute",237), ("icirc",238), ("iexcl",161), ("igrave",236), ("image",8465),
  ("infin",8734), ("int",8747), ("iota",953), ("iquest",191), ("isin",8712), ("iuml",239), ("kappa",954), ("lArr",8656),
  ("lambda",955), ("lang",9001), ("laquo",171), ("larr",8592), ("lceil",8968), ("ldquo",8220), ("le",8804), ("lfloor",8970),
  ("lowast",8727), ("loz",9674), ("lrm",8206), ("lsaquo",8249), ("lsquo",8216), ("lt",60), ("macr",175), ("mdash",8212),
  ("micro",181), ("middot",183), ("minus",8722), ("mu",956), ("nabla",8711), ("nbsp",160), ("ndash",8211), ("ne",8800),
  ("ni",8715), ("not",172), ("notin",8713), ("nsub",8836), ("ntilde",241), ("nu",957), ("oacute",243), ("ocirc",244),
  ("oelig",339), ("ograve",242), ("oline",8254), ("omega",969), ("omicron",959), ("oplus",8853), ("or",8744), ("ordf",170),
  ("ordm",186), ("oslash",248), ("otilde",245), ("otimes",8855), ("ouml",246), ("para",182), ("part",8706), ("permil",8240),
  ("perp",8869), ("phi",966), ("pi",960), ("piv",982), ("plusmn",177), ("pound",163), ("prime",8242), ("prod",8719),
  ("prop",8733), ("psi",968), ("quot",34), ("rArr",8658), ("radic",8730), ("rang",9002), ("raquo",187), ("rarr",8594),
  ("rceil",8969), ("rdquo",8221), ("real",8476), ("reg",174), ("rfloor",8971), ("rho",961), ("rlm",8207), ("rsaquo",8250),
  ("rsquo",8217), ("sbquo",8218), ("scaron",353), ("sdot",8901), ("sect",167), ("shy",173), ("sigma",963), ("sigmaf",962),
  ("sim",8764), ("spades",9824), ("sub",8834), ("sube",8838), ("sum",8721), ("sup",8835), ("sup1",185), ("sup2",178),
  ("sup3",179), ("supe",8839), ("szlig",223), ("tau",964), ("there4",8756), ("theta",952), ("thetasym",977), ("thinsp",8201),
  ("thorn",254), ("tilde",732), ("times",215), ("trade",8482), ("uArr",8657), ("uacute",250), ("uarr",8593), ("ucirc",251),
  ("ugrave",249), ("uml",168), ("upsih",978), ("upsilon",965), ("uuml",252), ("weierp",8472), ("xi",958), ("yacute",253),
  ("yen",165), ("yuml",255), ("zeta",950), ("zwj",8205), ("zwnj",8204)
].vector
