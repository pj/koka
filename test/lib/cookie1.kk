import std/net/url
import std/net/cookie

fun url( s : string ) : exn url
  parse-url(s).unjust

fun main()
  val now = 1700000000
  // dates (all three formats of RFC 2616, and odd ones)
  println(["Wed, 21 Oct 2015 07:28:00 GMT", "Wednesday, 21-Oct-15 07:28:00 GMT", "Wed Oct 21 07:28:00 2015",
           "21 oct 1970 00:00:00", "Thu, 01 Jan 1970 00:00:00 GMT", "bad date", "Wed, 32 Oct 2015 07:28:00 GMT"].map(parse-cookie-date))
  val u = url("https://www.example.com/app/page?x=1")
  println(parse-set-cookie("sid=abc123; Path=/; HttpOnly; Secure; SameSite=lax", u, now).map(show))
  println(parse-set-cookie("pref=dark; Max-Age=3600; Domain=.Example.com", u, now).map(show))
  println(parse-set-cookie("a=1", u, now).map(show))
  println(parse-set-cookie("evil=1; Domain=other.com", u, now).map(show))
  println(parse-set-cookie("tld=1; Domain=com", u, now).map(show))
  println(parse-set-cookie("nosecure=1; Secure", url("http://www.example.com/"), now).map(show))
  println(parse-set-cookie("=novalue", u, now).map(show))
  println(parse-set-cookie("old=1; Expires=Wed, 21 Oct 2015 07:28:00 GMT", u, now).map(show))
  // a jar
  val jar = cookie-jar().receive(["sid=abc123; Path=/; HttpOnly; Secure", "pref=dark; Max-Age=3600; Domain=example.com",
                                  "a=1", "deep=2; Path=/app/page"], u, now)
  println(jar.cookie-header(u, now))
  println(jar.cookie-header(url("http://www.example.com/app/x"), now))
  println(jar.cookie-header(url("https://api.example.com/"), now))
  println(jar.cookie-header(url("https://www.example.com/application"), now))
  println(jar.cookie-header(u, now + 4000))
  // replacing and deleting
  val jar2 = jar.receive(["a=2", "pref=; Max-Age=0; Domain=example.com"], u, now)
  println(jar2.cookie-header(u, now))
  println(jar2.clean(now, session = True).cookies.map(fn(c) c.name))
  // servers
  println(parse-cookies("a=1; b=\"two\"; =x; c=3=4; d"))
  println(set-cookie("sid", "xyz", max-age = Just(60), secure = True, http-only = True, same-site = "Strict"))
  println((path-match("/docs/web", "/docs"), path-match("/docsweb", "/docs"), path-match("/docs/", "/docs/"), domain-match("1.2.3.4", "2.3.4")))
