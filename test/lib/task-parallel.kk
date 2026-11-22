// Parallel collections give the same results as their sequential versions.
import std/os/task
import std/core/undiv

fun collatz( n : int ) : int
  fun go( m : int, steps : int ) : int
    if m <= 1 then steps
    elif m % 2 == 0 then go(pretend-decreasing(m / 2), steps + 1)
    else go(pretend-decreasing(3 * m + 1), steps + 1)
  go(n, 0)

fun main()
  val xs = list(1, 20000)
  val seq = xs.map(collatz)
  println(xs.par-map(collatz) == seq)
  println(xs.par-map(collatz, chunk-size = 7) == seq)
  println(xs.vector.par-map(collatz).list == seq)
  println(xs.par-filter(fn(x) collatz(x) > 100).length == xs.filter(fn(x) collatz(x) > 100).length)
  println(xs.par-map-reduce(collatz, fn(a, b) a + b, 0))
  println(seq.foldl(0, fn(a, b) a + b))
  // order is kept for a non-commutative combine
  println(list(1, 30).map(show).par-reduce(fn(a, b) a ++ b, "", chunk-size = 4) == list(1, 30).map(show).join)
  println((xs.par-any(fn(x) collatz(x) == 0), xs.par-any(fn(x) x == 19999), xs.par-all(fn(x) collatz(x) >= 0)))
  println(([] : list<int>).par-map(collatz))
  println([5].par-map(collatz))
