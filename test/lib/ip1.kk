import std/net/ip

fun p( s : string ) : string
  match parse-ip(s)
    Just(a) -> a.show
    Nothing -> "invalid"

fun main()
  val addrs = ["192.168.1.20", "0.0.0.0", "255.255.255.255", "256.1.1.1", "1.2.3", "01.2.3.4", "1.2.3.4.5", "1..2.3",
               "::", "::1", "2001:DB8:0:0:0:0:0:1", "2001:db8:0:0:1:0:0:1", "2001:0db8:0000:0000:0000:ff00:0042:8329",
               "fe80::1:2", "1:2:3:4:5:6:7:8", "1:0:0:0:0:0:0:8", "1::2::3", "1:2:3:4:5:6:7:8:9", "::ffff:1.2.3.4",
               "64:ff9b::192.0.2.33", "12345::", "g::1", "1:2:3:4:5:6:7::", "::1:2:3:4:5:6:7", "1:2:3:4:5:6:1.2.3.4"]
  addrs.foreach(fn(s) println(s ++ " -> " ++ p(s)))
  val net = parse-cidr("192.168.0.0/16").unjust
  println((net.show, net.size, net.last.show, net.netmask.show))
  println(["192.168.255.255", "192.169.0.0", "10.0.0.1", "::1"].map(fn(s) net.contains(parse-ip(s).unjust)))
  println(parse-cidr("10.1.2.3/8").map(show))
  println(parse-cidr("2001:db8::/32").map(fn(n) (n.show, n.last.show, n.contains(parse-ip("2001:db8:ffff::1").unjust))))
  println([parse-cidr("1.2.3.4/33"), parse-cidr("1.2.3.4/"), parse-cidr("x/8")].map(fn(m) m.map(show)))
  println(parse-cidr("10.0.0.0/24").unjust.is-subnet(parse-cidr("10.0.0.0/8").unjust))
  println(parse-cidr("10.0.0.0/30").unjust.nth(3).map(show))
  val a = parse-ip("10.1.2.3").unjust
  println((a.is-private, a.is-loopback, parse-ip("::1").unjust.is-loopback, parse-ip("fe80::1").unjust.is-link-local,
           parse-ip("239.1.1.1").unjust.is-multicast))
  println(parse-ip("::ffff:10.0.0.1").unjust.ipv4-mapped.map(show))
  println(parse-ip("2001:db8::1").unjust.bytes.list)
  println(ip-from-bytes(parse-ip("1.2.3.4").unjust.bytes).map(show))
  println([parse-ip("::1").unjust, parse-ip("10.0.0.1").unjust, parse-ip("9.0.0.1").unjust].sort.map(show))
