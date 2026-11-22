import std/os/path
import std/os/fs

fun main()
  with-temp-dir fn(dir)
    val p = dir / "data.lock"
    write-text-file(p, "x")
    val a = open-file(p, Read)
    val b = open-file(p, Append)
    // exclusive excludes everything else
    a.lock
    println(("b exclusive while a exclusive", b.try-lock))
    println(("b shared while a exclusive", b.try-lock(Shared)))
    a.unlock
    println(("b exclusive after unlock", b.try-lock))
    println(("a shared while b exclusive", a.try-lock(Shared)))
    b.unlock
    // shared locks coexist
    a.lock(Shared)
    println(("b shared while a shared", b.try-lock(Shared)))
    println(("a exclusive while b shared", a.try-lock(Exclusive)))
    b.unlock
    println(("a exclusive after b unlocks", a.try-lock(Exclusive)))
    // closing releases the lock
    a.close
    println(("b exclusive after a closes", b.try-lock))
    b.close
    println(catch(fn(e) e.message.contains("unable to lock").show, { b.lock; "locked a closed file" }))
    // with-file and a lock around writing
    with-file(p, Append) fn(f)
      f.lock
      f.write-text("y")
    println(read-text-file(p))
