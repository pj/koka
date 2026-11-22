// Terminal styles and key parsing; size and raw mode are checked to be safe
// when the tests do not run in a terminal (they are run with pipes).
import std/os/terminal
import std/os/io

fun visible( s : string ) : string
  s.replace-all("\x1B", "^[")

fun main()
  println("error".fg(Red).bold.visible)
  println("x".fg(BrightCyan).bg(Indexed(236)).visible)
  println("rgb".fg(Rgb(255, 128, 300)).underline.italic.visible)
  println(("a".dim ++ "b".inverse ++ "c".strikethrough ++ "d".blink).visible)
  println(hyperlink("koka", "https://koka-lang.github.io").visible)
  val fancy = "plain " ++ "red".fg(Red) ++ " " ++ hyperlink("link", "http://x") ++ " " ++ cursor-up(2) ++ "end" ++ reset
  println(fancy.strip-ansi)
  println(fancy.visible-length)
  println((cursor-to(3, 7) ++ clear-line ++ clear-screen ++ hide-cursor ++ show-cursor).visible)
  println(parse-keys("ab\x1B[A\x1B[B\x1B[C\x1B[D\x1B[3~\x1B[5~\x1BOP\x1B[15~\r\t\x7F\x03\x1B\x1B[1;5C"))
  println(parse-keys("é\r\n"))
  // size and raw mode only where there is a terminal
  println(terminal-size().is-just == (stdout-is-tty() || stderr-is-tty()))
  println(with-raw-mode(fn(ok) ok) == stdin-is-tty())
