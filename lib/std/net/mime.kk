/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/

/* MIME types of file names, and `multipart/form-data` bodies (RFC 7578).

   ```
   mime-type("photo.JPG")            // Just("image/jpeg")
   mime-type-or-default("data.xyz")  // "application/octet-stream"

   val parts = [form-field("title", "Hello"),
                form-file("upload", "notes.txt", "some text".bytes)]
   val boundary = new-boundary()
   val body = multipart-encode(parts, boundary)
   // send `body` with the header Content-Type: multipart-content-type(boundary)
   multipart-decode(body, multipart-content-type(boundary))   // Just(parts)
   ```
*/
module std/net/mime

import std/core/undiv
import std/num/random

// ----------------------------------------------------------------------------
// MIME types
// ----------------------------------------------------------------------------

// Common file extensions and their MIME types, sorted by extension.
val mime-types : vector<(string, string)> = [
  ("7z", "application/x-7z-compressed"), ("aac", "audio/aac"), ("apng", "image/apng"), ("avi", "video/x-msvideo"),
  ("avif", "image/avif"), ("bin", "application/octet-stream"), ("bmp", "image/bmp"), ("bz2", "application/x-bzip2"),
  ("c", "text/x-c"), ("cjs", "text/javascript"), ("css", "text/css"), ("csv", "text/csv"),
  ("doc", "application/msword"), ("docx", "application/vnd.openxmlformats-officedocument.wordprocessingml.document"),
  ("eot", "application/vnd.ms-fontobject"), ("epub", "application/epub+zip"), ("flac", "audio/flac"),
  ("gif", "image/gif"), ("gz", "application/gzip"), ("h", "text/x-c"), ("heic", "image/heic"), ("htm", "text/html"),
  ("html", "text/html"), ("ico", "image/vnd.microsoft.icon"), ("ics", "text/calendar"), ("jar", "application/java-archive"),
  ("jpeg", "image/jpeg"), ("jpg", "image/jpeg"), ("js", "text/javascript"), ("json", "application/json"),
  ("jsonld", "application/ld+json"), ("kk", "text/x-koka"), ("m4a", "audio/mp4"), ("md", "text/markdown"),
  ("mid", "audio/midi"), ("midi", "audio/midi"), ("mjs", "text/javascript"), ("mkv", "video/x-matroska"),
  ("mov", "video/quicktime"), ("mp3", "audio/mpeg"), ("mp4", "video/mp4"), ("mpeg", "video/mpeg"),
  ("odp", "application/vnd.oasis.opendocument.presentation"), ("ods", "application/vnd.oasis.opendocument.spreadsheet"),
  ("odt", "application/vnd.oasis.opendocument.text"), ("oga", "audio/ogg"), ("ogg", "audio/ogg"), ("ogv", "video/ogg"),
  ("opus", "audio/opus"), ("otf", "font/otf"), ("pdf", "application/pdf"), ("png", "image/png"),
  ("ppt", "application/vnd.ms-powerpoint"), ("pptx", "application/vnd.openxmlformats-officedocument.presentationml.presentation"),
  ("rar", "application/vnd.rar"), ("rtf", "application/rtf"), ("sh", "application/x-sh"), ("svg", "image/svg+xml"),
  ("tar", "application/x-tar"), ("tif", "image/tiff"), ("tiff", "image/tiff"), ("toml", "application/toml"),
  ("ts", "video/mp2t"), ("ttf", "font/ttf"), ("txt", "text/plain"), ("wasm", "application/wasm"), ("wav", "audio/wav"),
  ("weba", "audio/webm"), ("webm", "video/webm"), ("webmanifest", "application/manifest+json"), ("webp", "image/webp"),
  ("woff", "font/woff"), ("woff2", "font/woff2"), ("xhtml", "application/xhtml+xml"), ("xls", "application/vnd.ms-excel"),
  ("xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"), ("xml", "application/xml"),
  ("yaml", "application/yaml"), ("yml", "application/yaml"), ("zip", "application/zip"), ("zst", "application/zstd")
].vector

// The extension of a file name or path (after the last `.` of the last
// component), in lower case; or the argument itself if it has no `.`.
fun extension-of( name : string ) : string
  val base = name.split("/").last.default(name).split("\\").last.default(name)
  match base.find-last(".")
    Just(sl) -> sl.after.string.to-lower
    Nothing -> base.to-lower

// The MIME type of a file name, path or extension (`"index.html"`,
// `"/tmp/a.PNG"`, `"json"`), for common types; `Nothing` if unknown. Text
// types are returned without a `charset` parameter.
pub fun mime-type( name : string ) : maybe<string>
  val ext = extension-of(name)
  match mime-types.binary-search-by(fn((e, _)) cmp(e, ext))
    Just(i) -> mime-types.at(i).map(snd)
    Nothing -> Nothing

// The MIME type of a file name, or `fallback` (`application/octet-stream`) if unknown.
pub fun mime-type-or-default( name : string, fallback : string = "application/octet-stream" ) : string
  mime-type(name).default(fallback)

// The usual extension of a MIME type (without the dot), if it is in the table.
pub fun mime-extension( mime : string ) : maybe<string>
  val m = mime.split(";").head.default("").trim.to-lower
  val preferred = [("text/html", "html"), ("image/jpeg", "jpg"), ("text/javascript", "js"), ("audio/midi", "mid"),
                   ("image/tiff", "tiff"), ("application/yaml", "yaml"), ("audio/ogg", "ogg"), ("text/x-c", "c")]
  match preferred.lookup(fn(t) t == m)
    Just(ext) -> Just(ext)
    Nothing -> mime-types.list.find(fn((_, t)) t == m).map(fst)

// Is the MIME type textual (`text/*`, JSON, XML, JavaScript, and `+json`/`+xml` types)?
pub fun is-text-mime( mime : string ) : bool
  val m = mime.split(";").head.default("").trim.to-lower
  m.starts-with("text/").is-just || m == "application/json" || m == "application/xml" ||
  m == "application/javascript" || m.ends-with("+json").is-just || m.ends-with("+xml").is-just ||
  m == "application/toml" || m == "application/yaml" || m == "image/svg+xml"

// ----------------------------------------------------------------------------
// Header parameters
// ----------------------------------------------------------------------------

// The parameters of a header value such as `form-data; name="a"; filename="b.txt"`
// or `multipart/form-data; boundary=xyz`: the value before the first `;`
// (lower case), and the parameters (names in lower case, quotes removed).
pub fun header-params( value : string ) : (string, list<(string, string)>)
  val cs = value.list
  val (main, rest) = cs.span(fn(c) c != ';')
  (main.string.trim.to-lower, params(rest))

fun params( cs : list<char> ) : list<(string, string)>
  match cs
    Cons(';', rest) ->
      val rest1 = rest.drop-while(is-white)
      val (name, after-name) = rest1.span(fn(c) c != '=' && c != ';')
      match after-name
        Cons('=', vs) ->
          val vs1 = vs.drop-while(is-white)
          val (v, after) = match vs1
            Cons('"', q) -> quoted(q, [])
            _ ->
              val (plain, after-plain) = vs1.span(fn(c) c != ';')
              (plain.string.trim, after-plain)
          Cons((name.string.trim.to-lower, v), params(pretend-decreasing(after)))
        _ ->
          if name.string.trim.is-empty then params(pretend-decreasing(after-name))
          else Cons((name.string.trim.to-lower, ""), params(pretend-decreasing(after-name)))
    Cons(_, rest) -> params(rest)
    Nil -> []

// A quoted string after its opening quote: the text and the rest after the closing quote.
fun quoted( cs : list<char>, acc : list<char> ) : (string, list<char>)
  match cs
    Cons('\\', Cons(c, rest)) -> quoted(rest, Cons(c, acc))
    Cons('"', rest) -> (acc.reverse.string, rest.drop-while(fn(c) c != ';'))
    Cons(c, rest) -> quoted(rest, Cons(c, acc))
    Nil -> (acc.reverse.string, [])

// ----------------------------------------------------------------------------
// multipart/form-data
// ----------------------------------------------------------------------------

// A part of a `multipart/form-data` body: a form field or a file.
pub struct form-part
  name : string
  data : bytes
  filename : maybe<string> = Nothing
  content-type : maybe<string> = Nothing
  headers : list<(string, string)> = []    // other headers of the part

// A text field.
pub fun form-field( name : string, value : string ) : form-part
  Form-part(name, value.bytes)

// A file, with its MIME type guessed from the file name unless given.
pub fun form-file( name : string, filename : string, data : bytes, content-type : string = "" ) : form-part
  Form-part(name, data, Just(filename), Just(if content-type.is-empty then mime-type-or-default(filename) else content-type))

// The value of a text field (the data as UTF-8).
pub fun text( p : form-part ) : string
  p.data.string

pub fun form-part/show( p : form-part ) : string
  "form-part(" ++ p.name.show ++ ", " ++ p.data.length.show ++ " bytes" ++
  p.filename.map(fn(f) ", filename=" ++ f.show).default("") ++
  p.content-type.map(fn(t) ", " ++ t).default("") ++ ")"

pub fun form-part/(==)( a : form-part, b : form-part ) : bool
  a.name == b.name && a.data.list == b.data.list && a.filename == b.filename && a.content-type == b.content-type

// A random boundary (30 letters and digits).
pub fun new-boundary() : ndet string
  val alphabet = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ".vector
  "koka" ++ list(1, 26).map(fn(_) alphabet.at(srandom-int().abs % 62).default('x')).string

// The `Content-Type` header value for a multipart form body with `boundary`.
pub fun multipart-content-type( boundary : string ) : string
  "multipart/form-data; boundary=" ++ boundary

// In a quoted parameter: `"`, CR and LF are percent-encoded (as browsers do).
fun quote-param( s : string ) : string
  "\"" ++ s.list.map(fn(c) match c { '"' -> "%22"; '\r' -> "%0D"; '\n' -> "%0A"; _ -> c.string }).join ++ "\""

// Encode parts as a `multipart/form-data` body with `boundary` (see
// `new-boundary`); the boundary must not occur in the data.
pub fun multipart-encode( parts : list<form-part>, boundary : string ) : bytes
  val pieces = parts.flatmap fn(p)
    val disposition = "Content-Disposition: form-data; name=" ++ quote-param(p.name) ++
                      p.filename.map(fn(f) "; filename=" ++ quote-param(f)).default("")
    val hs = Cons(disposition, p.content-type.map(fn(t) ["Content-Type: " ++ t]).default([]) ++
                               p.headers.map(fn((n, v)) n ++ ": " ++ v))
    [("--" ++ boundary ++ "\r\n" ++ hs.join("\r\n") ++ "\r\n\r\n").bytes, p.data, "\r\n".bytes]
  (pieces ++ [("--" ++ boundary ++ "--\r\n").bytes]).join

fun byte-at( b : bytes, i : int ) : int
  b.unsafe-index(i.ssize_t).int

// The first occurrence of `pat` in `b` at or after `from`.
fun find-bytes( b : bytes, pat : bytes, from : int ) : maybe<int>
  val n = b.length
  val m = pat.length
  val first = if m > 0 then pat.byte-at(0) else 0
  fun matches( i : int, j : int ) : bool
    if j >= m then True
    elif b.byte-at(i + j) != pat.byte-at(j) then False
    else matches(i, pretend-decreasing(j + 1))
  fun go( i : int ) : maybe<int>
    if i + m > n then Nothing
    elif b.byte-at(i) == first && matches(i, 1) then Just(i)
    else go(pretend-decreasing(i + 1))
  if m == 0 then Just(from) else go(from)

// Decode a `multipart/form-data` (or other `multipart/*`) body, given the
// value of its `Content-Type` header (which carries the boundary). `Nothing`
// if the body is malformed.
pub fun multipart-decode( body : bytes, content-type : string ) : maybe<list<form-part>>
  val (main, ps) = header-params(content-type)
  match ps.lookup(fn(n) n == "boundary")
    Just(boundary) | main.starts-with("multipart/").is-just && !boundary.is-empty ->
      val delim = ("--" ++ boundary).bytes
      val next-delim = ("\r\n--" ++ boundary).bytes
      match find-bytes(body, delim, 0)
        Just(start) | start == 0 || find-bytes(body, next-delim, start - 2) == Just(start - 2) ->
          decode-parts(body, start + delim.length, next-delim, [])
        _ -> Nothing
    _ -> Nothing

// After a delimiter at `pos`: either `--` (the end) or the rest of the line and a part.
fun decode-parts( body : bytes, pos : int, next-delim : bytes, acc : list<form-part> ) : maybe<list<form-part>>
  if pos + 2 <= body.length && body.byte-at(pos) == 45 && body.byte-at(pos + 1) == 45 then Just(acc.reverse)
  else match find-bytes(body, "\r\n".bytes, pos)
    Nothing -> Nothing
    Just(eol) ->
      val part-start = eol + 2
      match find-bytes(body, next-delim, part-start)
        Nothing -> Nothing
        Just(part-end) ->
          match decode-part(body.subbytes(part-start, part-end - part-start))
            Nothing -> Nothing
            Just(p) -> decode-parts(body, pretend-decreasing(part-end + next-delim.length), next-delim, Cons(p, acc))

fun decode-part( b : bytes ) : maybe<form-part>
  // the headers end with an empty line (a part without headers starts with one)
  val (head, data) = if b.length >= 2 && b.byte-at(0) == 13 && b.byte-at(1) == 10 then ("", b.subbytes(2))
    else match find-bytes(b, "\r\n\r\n".bytes, 0)
      Just(i) -> (b.subbytes(0, i).string, b.subbytes(i + 4))
      Nothing -> ("\u0000", bytes/empty)
  if head == "\u0000" then Nothing
  else
    val hs = head.split("\r\n").filter(fn(l) !l.is-empty).map fn(l)
      match l.find(":")
        Just(sl) -> (sl.before.string.trim, sl.after.string.trim)
        Nothing -> (l.trim, "")
    fun header( name : string ) : maybe<string>
      hs.lookup(fn(n) n.to-lower == name)
    val (_, dparams) = header-params(header("content-disposition").default(""))
    val name = dparams.lookup(fn(n) n == "name").default("")
    val filename = dparams.lookup(fn(n) n == "filename")
    val others = hs.filter(fn((n, _)) n.to-lower != "content-disposition" && n.to-lower != "content-type")
    Just(Form-part(name, data, filename, header("content-type"), others))
