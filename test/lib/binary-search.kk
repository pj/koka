fun main()
  val v = [1, 3, 3, 3, 7, 9].vector
  println([0, 1, 2, 3, 7, 9, 10].map(fn(x) (x, v.binary-search(x), v.lower-bound(x), v.upper-bound(x))).show)
  println(([] : list<int>).vector.binary-search(5))
  println(v.partition-point(fn(x) x < 5))
  val words = ["apple", "banana", "cherry", "date"].vector
  println(words.binary-search("cherry"))
  println(words.binary-search-by(fn(w) cmp(w, "banana")))
  println([10, 20, 30].binary-search(30))
  // against a linear scan
  val big = list(0, 999).map(fn(i) (i * 7) / 3).vector
  val ok = list(-5, 2400).all fn(x)
    val lin = big.list.index-of(fn(y) y == x)
    val bs = big.binary-search(x)
    (if lin < 0 then Nothing else Just(lin)) == bs && big.lower-bound(x) == big.list.filter(fn(y) y < x).length
  println(ok)
