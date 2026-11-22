import std/text/encoding

fun main()
  println(html-escape("<a href='x' title=\"y\">Tom & Jerry</a>"))
  println(html-escape("it's \"quoted\" & <b>", quotes = False))
  println(html-unescape("&lt;p&gt;caf&eacute; &amp; cr&#232;me &#x1F600; &euro;5&nbsp;&copy;&apos;&quot;"))
  println(html-unescape("AT&T &unknown; &amp &#; &#xZZ; &#0; &#xD800; &#1114112; a&b"))
  println(html-unescape("&Alpha;&alpha;&Omega;&hearts;&rarr;&zwj;").list.map(fn(c) c.int))
  val samples = ["", "plain", "<>&\"'", "ünïcödé & <tags>", "&amp;already"]
  println(samples.all(fn(s) html-unescape(html-escape(s)) == s))
