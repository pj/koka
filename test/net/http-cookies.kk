import std/async
import std/async/os/net
import std/async/os/http

fun route( req : http-request ) : <async,exn,ndet> http-response
  val got = req.header("Cookie").default("-")
  match req.path
    "/login" -> Http-response(302, "Found", [("Location", "/home"), ("Set-Cookie", set-cookie("sid", "s1", http-only = True)),
                                             ("Set-Cookie", "theme=dark; Path=/home"), ("Set-Cookie", "tls-only=1; Secure"),
                                             ("Content-Length", "0")])
    "/home" -> text-response(200, "home sees " ++ got)
    "/other" -> text-response(200, "other sees " ++ got)
    "/logout" -> Http-response(200, "OK", [("Set-Cookie", set-cookie("sid", "", max-age = Just(0)))], "bye".bytes)
    _ -> text-response(404, "no route")

fun main()
  val server = tcp-listen("127.0.0.1", 0)
  val base = "http://127.0.0.1:" ++ server.local-port.show
  val out = firstof({ http-serve(server, route); [] }, {
    with client = http-client()
    val r1 = client.http-get(base ++ "/login")
    val r2 = client.http-get(base ++ "/other")
    val r3 = client.http-get(base ++ "/other", headers = [("Cookie", "mine=1")])
    val names = client.cookies.cookies.map(fn(c) c.name)
    val r4 = client.http-get(base ++ "/logout")
    val r5 = client.http-get(base ++ "/home")
    with plain = http-client(cookies = False)
    val r6 = plain.http-get(base ++ "/login")
    val r7 = plain.http-get(base ++ "/other")
    [r1.body-text, r2.body-text, r3.body-text, names.show, r4.body-text, r5.body-text, r6.body-text, r7.body-text]
  })
  out.foreach(println)
  server.close
