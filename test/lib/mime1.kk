import std/net/mime

fun main()
  println(["index.html", "/tmp/photo.JPG", "a/b.tar.gz", "json", "C:\\x\\doc.PDF", "noext", "x.unknown", "font.woff2"].map(mime-type))
  println((mime-type-or-default("data.xyz"), mime-extension("image/png"), mime-extension("text/html; charset=utf-8")))
  println(["text/plain; charset=utf-8", "application/ld+json", "image/png", "image/svg+xml"].map(is-text-mime))
  println(header-params("form-data; name=\"field\"; filename=\"a \\\"b\\\".txt\""))
  println(header-params("Multipart/Form-Data; boundary=abc123 ; charset=utf-8"))
  val parts = [form-field("title", "Hello, wörld"), form-file("upload", "notes.txt", "line 1\r\nline 2\r\n".bytes),
               form-file("bin", "x.bin", [0, 13, 10, 45, 45, 255].vector.bytes), form-field("empty", ""),
               form-field("quote\"name", "v")]
  val boundary = "XyZ123"
  val body = multipart-encode(parts, boundary)
  println(multipart-encode(parts.take(2), boundary).string.replace-all("\r\n", "|"))
  match multipart-decode(body, multipart-content-type(boundary))
    Just(ps) ->
      ps.foreach(fn(p) println(p.show))
      println(zipwith(ps.take(4), parts.take(4), fn(a, b) a == b).all(fn(x) x) && ps.length == parts.length)
      println(ps.map(fn(p) p.name))
    Nothing -> println("decode failed")
  // a body as browsers send it, with a preamble and a part without content type
  val browser = "preamble\r\n--b\r\nContent-Disposition: form-data; name=\"a\"\r\n\r\n1\r\n--b\r\nContent-Disposition: form-data; name=\"f\"; filename=\"\"\r\nContent-Type: application/octet-stream\r\n\r\n\r\n--b--\r\nepilogue"
  println(multipart-decode(browser.bytes, "multipart/form-data; boundary=b").map(fn(ps) ps.map(fn(p) (p.name, p.text, p.filename))))
  println(multipart-decode("--b\r\nno end".bytes, "multipart/form-data; boundary=b").is-just)
  println(multipart-decode(body, "text/plain").is-just)
  println(new-boundary().count)
