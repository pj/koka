// Local (Unix domain) sockets: echo, several clients, HTTP over a local
// socket, and errors.
import std/core/undiv
import std/async
import std/async/os/net
import std/async/os/http
import std/os/path
import std/os/fs
import std/os/env

// (messages end with a newline: Windows named pipes have no half close)
fun read-line( c : tcp-socket, acc : string ) : <async,exn,div> string
  match acc.find("\n")
    Just(sl) -> sl.before.string
    Nothing ->
      val more = c.read
      if more.is-empty then acc else read-line(c, acc ++ more.string)

fun echo-server( srv : tcp-server ) : <async,exn,ndet> ()
  srv.serve fn(conn)
    val line = pretend-no-div { conn.read-line("") }
    conn.write-text(line ++ "\n")

fun client( p : string, i : int ) : <async,exn,net> (string, bool)
  with c = local-connect(p)
  c.write-text("client " ++ i.show ++ "\n")
  (pretend-no-div { c.read-line("") }, c.peer-address == (p, 0))

fun main()
  val dir = create-temp-dir("koka-sock-")
  val windows = get-os-name().starts-with("windows").is-just
  val pid = get-process-id()
  fun sock-path( name : string ) : string
    if windows then "\\\\.\\pipe\\koka-" ++ name ++ "-" ++ pid.show else (dir / name).string
  val p = sock-path("echo.sock")
  val srv = local-listen(p)
  println(srv.local-address == (p, 0))
  val replies = firstof({ echo-server(srv); [] }, {
    interleaved(list(1, 5).map(fn(i) fn() client(p, i)))
  })
  replies.foreach(fn(r) println(r.show))
  srv.close
  println(windows || !path-exists(p.path))
  // HTTP over a local socket
  val hp = sock-path("http.sock")
  val hsrv = local-listen(hp)
  val body = firstof({ http-serve(hsrv, fn(req) text-response(200, "hello over " ++ req.path)); "" }, {
    with c = local-connect(hp)
    c.write-text("GET /local HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
    val res = c.read-all-text
    res.split("\r\n\r\n").last.default("")
  })
  println(body)
  hsrv.close
  // errors
  println(catch(fn(e) e.message.contains("connect to").show, { val _ = local-connect(sock-path("missing.sock")); "connected" }))
  val busy = local-listen(sock-path("busy.sock"))
  println(catch(fn(e) e.message.contains("listen on").show, { val _ = local-listen(sock-path("busy.sock")); "listening twice" }))
  busy.close
  remove-dir-all(dir)
