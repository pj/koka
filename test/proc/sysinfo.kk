// System information: checked against the environment and plausibility, since
// the values differ between machines.
import std/os/env

fun main()
  val host = get-host-name()
  val user = get-user-name()
  val pid = get-process-id()
  println(("host name known", !host.is-empty))
  println(("user name known", !user.is-empty))
  // the user name matches the environment where it is set
  val env-user = get-env-value("USER").default(get-env-value("USERNAME").default(user))
  println(("user name matches", env-user.is-empty || env-user == user || env-user.to-lower == user.to-lower))
  println(("pid positive", pid > 0))
  println(("cpu count positive", get-cpu-count() >= 1))
  println(("memory at least 64 MiB", get-total-memory() >= 64 * 1024 * 1024))
  val os = get-os-name()
  println(("release known", os.starts-with("windows").is-just || !get-os-release().is-empty))
