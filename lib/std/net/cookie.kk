/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/

/* HTTP cookies (RFC 6265).

   For clients, a `:cookie-jar` stores the cookies servers set with
   `Set-Cookie` headers and gives the `Cookie` header for a request:

   ```
   val jar = cookie-jar().receive(["sid=abc; Path=/; HttpOnly"], u, now)
   jar.cookie-header(u, now)      // Just("sid=abc")
   ```

   (The `http-client` of `std/async/os/http` keeps a jar by itself.) Times
   are Unix times in seconds. For servers, `parse-cookies` reads a `Cookie`
   header and `set-cookie` writes a `Set-Cookie` header value.

   Domains are matched as RFC 6265 describes, but without a public suffix
   list: a server can set a cookie for its own domain and parent domains with
   at least one dot (so `a.example.com` can set one for `example.com`, but no
   one for `com`; for `co.uk` and the like this is too lenient).
*/
module std/net/cookie

import std/core/undiv
import std/net/url

// A cookie stored by a client.
pub struct cookie
  name : string
  value : string
  domain : string             // lower case, without a leading dot
  host-only : bool = True     // only for `domain` itself, not its subdomains
  path : string = "/"
  expires : maybe<int> = Nothing   // Unix time in seconds; `Nothing` for a session cookie
  secure : bool = False       // only sent over `https`
  http-only : bool = False
  same-site : string = ""     // `"Strict"`, `"Lax"`, `"None"`, or `""` if not given

pub fun cookie/show( c : cookie ) : string
  c.name ++ "=" ++ c.value ++ "; domain=" ++ c.domain ++ (if c.host-only then " (host only)" else "") ++
  "; path=" ++ c.path ++ c.expires.map(fn(t) "; expires=" ++ t.show).default("") ++
  (if c.secure then "; secure" else "") ++ (if c.http-only then "; httponly" else "") ++
  (if c.same-site.is-empty then "" else "; samesite=" ++ c.same-site)

// ----------------------------------------------------------------------------
// Dates (RFC 6265 section 5.1.1)
// ----------------------------------------------------------------------------

fun is-date-delimiter( c : char ) : bool
  val i = c.int
  i == 0x09 || (i >= 0x20 && i <= 0x2F) || (i >= 0x3B && i <= 0x40) || (i >= 0x5B && i <= 0x60) || (i >= 0x7B && i <= 0x7E)

fun digits-prefix( s : string, min-len : int, max-len : int ) : maybe<int>
  val ds = s.list.take-while(is-digit)
  if ds.length < min-len || ds.length > max-len then Nothing else ds.string.parse-int

// Days since 1970-01-01 of a date in the proleptic Gregorian calendar.
fun days-from-civil( y0 : int, m : int, d : int ) : int
  val y = if m <= 2 then y0 - 1 else y0
  val era = (if y >= 0 then y else y - 399) / 400
  val yoe = y - era * 400
  val doy = (153 * (if m > 2 then m - 3 else m + 9) + 2) / 5 + d - 1
  val doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468

val month-names = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

// Parse a cookie date (as in `Expires=Wed, 21 Oct 2015 07:28:00 GMT`, and
// the other formats RFC 6265 accepts) to a Unix time in seconds.
pub fun parse-cookie-date( s : string ) : maybe<int>
  val tokens = s.list.split-by(is-date-delimiter).map(string).filter(fn(t) !t.is-empty)
  // (time, day, month, year) as found so far
  val found = tokens.foldl((Nothing, Nothing, Nothing, Nothing)) fn((time, day, month, year), t)
    if time.is-nothing && t.contains(":") then
      match t.list.take-while(fn(c) c.is-digit || c == ':').string.split(":")
        [h, mi, se] -> match (digits-prefix(h, 1, 2), digits-prefix(mi, 1, 2), digits-prefix(se, 1, 2))
          (Just(hh), Just(mm), Just(ss)) -> (Just((hh, mm, ss)), day, month, year)
          _ -> (time, day, month, year)
        _ -> (time, day, month, year)
    elif day.is-nothing && digits-prefix(t, 1, 2).is-just then
      (time, digits-prefix(t, 1, 2), month, year)
    elif month.is-nothing && t.count >= 3 && month-names.any(fn(m) m == t.to-lower.list.take(3).string) then
      val m = month-names.index-of(fn(m) m == t.to-lower.list.take(3).string) + 1
      (time, day, Just(m), year)
    elif year.is-nothing && digits-prefix(t, 2, 4).is-just then
      (time, day, month, digits-prefix(t, 2, 4))
    else (time, day, month, year)
  match found
    (Just((hh, mm, ss)), Just(d), Just(m), Just(y0)) ->
      val y = if y0 >= 70 && y0 <= 99 then y0 + 1900 elif y0 >= 0 && y0 <= 69 then y0 + 2000 else y0
      if d < 1 || d > 31 || y < 1601 || hh > 23 || mm > 59 || ss > 59 then Nothing
      else Just(days-from-civil(y, m, d) * 86400 + hh * 3600 + mm * 60 + ss)
    _ -> Nothing

// Split a list at the elements where `pred` holds (dropping them).
fun split-by( xs : list<char>, pred : char -> bool ) : list<list<char>>
  match xs
    Nil -> [[]]
    Cons(c, rest) ->
      val parts = split-by(rest, pred)
      if pred(c) then Cons([], parts)
      else match parts
        Cons(p, ps) -> Cons(Cons(c, p), ps)
        Nil -> [[c]]

// ----------------------------------------------------------------------------
// Set-Cookie
// ----------------------------------------------------------------------------

// The default path of a request path: up to (not including) its last `/`.
fun default-path( path : string ) : string
  if !path.starts-with("/").is-just then "/"
  else match path.find-last("/")
    Just(sl) -> if sl.before.string.is-empty then "/" else sl.before.string
    Nothing -> "/"

fun is-ip-literal( host : string ) : bool
  host.contains(":") || (host.list.all(fn(c) c.is-digit || c == '.') && !host.is-empty)

// Does `host` domain-match `domain`?
pub fun domain-match( host : string, domain : string ) : bool
  val h = host.to-lower
  h == domain || (h.ends-with("." ++ domain).is-just && !h.is-ip-literal)

// Does request path `path` path-match the cookie path `cpath`?
pub fun path-match( path : string, cpath : string ) : bool
  val p = if path.is-empty then "/" else path
  p == cpath || (p.starts-with(cpath).is-just && (cpath.ends-with("/").is-just || p.list.drop(cpath.count).head == Just('/')))

// Parse a `Set-Cookie` header value received for a request to `u` at Unix
// time `now`. `Nothing` if the cookie is invalid or must be ignored (a
// domain that does not match the host, or a `Secure` cookie over `http`).
pub fun parse-set-cookie( header : string, u : url, now : int ) : maybe<cookie>
  val pieces = header.split(";")
  val pair = pieces.head.default("")
  match pair.find("=")
    Nothing -> Nothing
    Just(sl) ->
      val name = sl.before.string.trim
      val value = sl.after.string.trim
      if name.is-empty then Nothing
      else
        val attrs = pieces.drop(1).map fn(a)
          match a.find("=")
            Just(asl) -> (asl.before.string.trim.to-lower, asl.after.string.trim)
            Nothing -> (a.trim.to-lower, "")
        fun attr( n : string ) : maybe<string>
          attrs.filter(fn((k, _)) k == n).last.map(snd)   // the last one counts
        val host = u.host.to-lower
        val max-age = attr("max-age").maybe(Nothing) fn(v)
          val digits = if v.starts-with("-").is-just then v.list.drop(1).string else v
          if digits.is-empty || !digits.list.all(is-digit) then Nothing
          else
            val n = digits.parse-int.default(0)
            Just(if v.starts-with("-").is-just || n <= 0 then 0 else now + n)
        val expires = match max-age
          Just(t) -> Just(t)
          Nothing -> attr("expires").maybe(Nothing, parse-cookie-date)
        val domain-attr = attr("domain").map(fn(d) (if d.starts-with(".").is-just then d.list.drop(1).string else d).to-lower)
        val path-attr = match attr("path") { Just(p) | p.starts-with("/").is-just -> Just(p); _ -> Nothing }
        val secure = attrs.any(fn((k, _)) k == "secure")
        val is-secure-scheme = u.scheme == "https" || u.scheme == "wss"
        val same-site = match attr("samesite").map(to-lower)
          Just("strict") -> "Strict"
          Just("lax") -> "Lax"
          Just("none") -> "None"
          _ -> ""
        val (domain, host-only, domain-ok) = match domain-attr
          Just(d) | !d.is-empty ->
            (d, False, domain-match(host, d) && (d.contains(".") || d == host))
          _ -> (host, True, True)
        if !domain-ok || (secure && !is-secure-scheme) then Nothing
        else Just(Cookie(name, value, domain, host-only, path-attr.default(default-path(u.path)), expires,
                         secure, attrs.any(fn((k, _)) k == "httponly"), same-site))

// ----------------------------------------------------------------------------
// Cookie jars
// ----------------------------------------------------------------------------

// The cookies a client keeps.
pub value struct cookie-jar
  cookies : list<cookie> = []

// An empty cookie jar.
pub fun cookie-jar() : cookie-jar
  Cookie-jar([])

fun is-expired( c : cookie, now : int ) : bool
  match c.expires
    Just(t) -> t <= now
    Nothing -> False

fun same-cookie( a : cookie, b : cookie ) : bool
  a.name == b.name && a.domain == b.domain && a.path == b.path

// Store a cookie, replacing one with the same name, domain and path. An
// expired cookie removes that cookie instead.
pub fun store( jar : cookie-jar, c : cookie, now : int ) : cookie-jar
  val others = jar.cookies.filter(fn(o) !same-cookie(o, c) && !o.is-expired(now))
  Cookie-jar(if c.is-expired(now) then others else others ++ [c])

// Store the cookies of the `Set-Cookie` headers of a response to a request to `u`.
pub fun receive( jar : cookie-jar, set-cookie-headers : list<string>, u : url, now : int ) : cookie-jar
  set-cookie-headers.foldl(jar) fn(j, h)
    match parse-set-cookie(h, u, now)
      Just(c) -> j.store(c, now)
      Nothing -> j

// The cookies to send with a request to `u` at time `now`: longer paths first.
pub fun cookies-for( jar : cookie-jar, u : url, now : int ) : list<cookie>
  val host = u.host.to-lower
  val over-tls = u.scheme == "https" || u.scheme == "wss"
  jar.cookies.filter(fn(c)
    !c.is-expired(now) &&
    (if c.host-only then host == c.domain else domain-match(host, c.domain)) &&
    path-match(u.path, c.path) && (!c.secure || over-tls)
  ).sort-by(fn(a, b) cmp(b.path.count, a.path.count))

// The `Cookie` header value for a request to `u`, if any cookies apply.
pub fun cookie-header( jar : cookie-jar, u : url, now : int ) : maybe<string>
  match jar.cookies-for(u, now)
    Nil -> Nothing
    cs -> Just(cs.map(fn(c) c.name ++ "=" ++ c.value).join("; "))

// Remove the expired cookies, and with `session = True` also the session cookies.
pub fun clean( jar : cookie-jar, now : int, session : bool = False ) : cookie-jar
  Cookie-jar(jar.cookies.filter(fn(c) !c.is-expired(now) && !(session && c.expires.is-nothing)))

// ----------------------------------------------------------------------------
// Servers
// ----------------------------------------------------------------------------

// The name/value pairs of a `Cookie` request header (`a=1; b=2`).
pub fun parse-cookies( header : string ) : list<(string, string)>
  header.split(";").filter-map fn(p)
    match p.find("=")
      Just(sl) | !sl.before.string.trim.is-empty ->
        val v = sl.after.string.trim
        val unquoted = if v.count >= 2 && v.starts-with("\"").is-just && v.ends-with("\"").is-just
                       then v.list.drop(1).take(v.count - 2).string else v
        Just((sl.before.string.trim, unquoted))
      _ -> Nothing

// A `Set-Cookie` header value. `max-age` in seconds (0 deletes the cookie);
// `same-site` is `"Strict"`, `"Lax"` or `"None"` (or `""` to leave it out).
pub fun set-cookie( name : string, value : string, max-age : maybe<int> = Nothing, path : string = "/",
                    domain : string = "", secure : bool = False, http-only : bool = False, same-site : string = "" ) : string
  val attrs = [name ++ "=" ++ value] ++
    max-age.map(fn(n) ["Max-Age=" ++ n.show]).default([]) ++
    (if path.is-empty then [] else ["Path=" ++ path]) ++
    (if domain.is-empty then [] else ["Domain=" ++ domain]) ++
    (if secure then ["Secure"] else []) ++
    (if http-only then ["HttpOnly"] else []) ++
    (if same-site.is-empty then [] else ["SameSite=" ++ same-site])
  attrs.join("; ")
