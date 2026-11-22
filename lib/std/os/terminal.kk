/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/

/* Terminals: size, colours and styles (ANSI escape sequences), cursor
   control, and raw keyboard input.

   ```
   println("error".fg(Red).bold ++ ": file not found")
   println("note".fg(Rgb(255, 128, 0)) ++ " " ++ "dim text".dim)
   match terminal-size()
     Just((cols, rows)) -> println("the terminal has " ++ cols.show ++ " columns")
     Nothing -> ()
   with-raw-mode
     val keys = read-keys()     // each key press, without waiting for Enter
     ...
   ```

   Styles only add escape sequences; whether to use them is up to the
   program: `use-color()` says whether standard output is a terminal that
   wants colours (respecting `NO_COLOR` and `TERM=dumb`). On Windows, call
   `enable-ansi()` once so the console interprets the sequences.
*/
module std/os/terminal

import std/core/undiv
import std/os/env
import std/os/io

extern import
  c  file "terminal-inline.c"
  js file "terminal-inline.js"

// ----------------------------------------------------------------------------
// Size and modes
// ----------------------------------------------------------------------------

extern term-size() : ndet int
  c  "kk_term_size"
  js "_term_size"

extern term-set-raw( enable : bool ) : io bool
  c  "kk_term_set_raw"
  js "_term_set_raw"

extern term-enable-ansi() : io bool
  c  "kk_term_enable_ansi"
  js inline "true"

// The size of the terminal as `(columns, rows)`, if standard output (or
// standard error) is a terminal.
pub fun terminal-size() : ndet maybe<(int, int)>
  val n = term-size()
  if n <= 0 then Nothing else Just((n / 65536, n % 65536))

// Let the Windows console interpret ANSI escape sequences (it does nothing
// elsewhere). Returns `False` if standard output is not a console.
pub fun enable-ansi() : io bool
  term-enable-ansi()

// Should the program use colours on standard output? `True` if it is a
// terminal, `NO_COLOR` is not set (see <https://no-color.org>) and `TERM` is
// not `dumb`; `FORCE_COLOR` (non-empty, not `0`) forces colours.
pub fun use-color() : <console,ndet> bool
  match get-env-value("FORCE_COLOR")
    Just(v) | !v.is-empty && v != "0" -> True
    _ -> stdout-is-tty() && get-env-value("NO_COLOR").default("").is-empty && get-env-value("TERM") != Just("dumb")

// Put standard input in raw mode (key presses are available at once,
// without echo, and Ctrl-C arrives as a key) while running `action`, and
// restore it afterwards. `action` gets `False` if standard input is not a
// terminal (then nothing changed).
pub fun with-raw-mode( action : bool -> <io|e> a ) : <io|e> a
  val ok = term-set-raw(True)
  with finally { if ok then { val _ = term-set-raw(False); () } }
  action(ok)

// ----------------------------------------------------------------------------
// Colours and styles
// ----------------------------------------------------------------------------

// A terminal colour.
pub type color
  Black
  Red
  Green
  Yellow
  Blue
  Magenta
  Cyan
  White
  BrightBlack     // (gray)
  BrightRed
  BrightGreen
  BrightYellow
  BrightBlue
  BrightMagenta
  BrightCyan
  BrightWhite
  Indexed( index : int )            // one of the 256 colours of xterm
  Rgb( r : int, g : int, b : int )  // a 24-bit colour

fun base-index( c : color ) : int
  match c
    Black -> 0
    Red -> 1
    Green -> 2
    Yellow -> 3
    Blue -> 4
    Magenta -> 5
    Cyan -> 6
    White -> 7
    BrightBlack -> 8
    BrightRed -> 9
    BrightGreen -> 10
    BrightYellow -> 11
    BrightBlue -> 12
    BrightMagenta -> 13
    BrightCyan -> 14
    BrightWhite -> 15
    _ -> -1

// The SGR parameters for a colour (`background` for the background).
fun color-params( c : color, background : bool ) : string
  val base = c.base-index
  if base >= 8 then ((if background then 100 else 90) + base - 8).show
  elif base >= 0 then ((if background then 40 else 30) + base).show
  else match c
    Indexed(i) -> (if background then "48;5;" else "38;5;") ++ max(0, min(255, i)).show
    Rgb(r, g, b) -> (if background then "48;2;" else "38;2;") ++ [r, g, b].map(fn(x) max(0, min(255, x)).show).join(";")
    _ -> "39"

fun sgr( params : string ) : string
  "\x1B[" ++ params ++ "m"

// The escape sequence that resets all colours and styles.
pub val reset = "\x1B[0m"

// Wrap `s` in a style that `off` ends.
fun styled( s : string, on : string, off : string ) : string
  sgr(on) ++ s ++ sgr(off)

// `s` in a foreground colour.
pub fun fg( s : string, c : color ) : string
  s.styled(c.color-params(False), "39")

// `s` on a background colour.
pub fun bg( s : string, c : color ) : string
  s.styled(c.color-params(True), "49")

pub fun bold( s : string ) : string
  s.styled("1", "22")

pub fun dim( s : string ) : string
  s.styled("2", "22")

pub fun italic( s : string ) : string
  s.styled("3", "23")

pub fun underline( s : string ) : string
  s.styled("4", "24")

pub fun blink( s : string ) : string
  s.styled("5", "25")

// Swap the foreground and background colours.
pub fun inverse( s : string ) : string
  s.styled("7", "27")

pub fun strikethrough( s : string ) : string
  s.styled("9", "29")

// A hyperlink (OSC 8), shown as `text` by terminals that support it.
pub fun hyperlink( text : string, url : string ) : string
  "\x1B]8;;" ++ url ++ "\x1B\\" ++ text ++ "\x1B]8;;\x1B\\"

// Remove ANSI escape sequences (CSI sequences such as colours and cursor
// moves, and OSC sequences such as hyperlinks) from `s`.
pub fun strip-ansi( s : string ) : string
  fun skip-csi( cs : list<char> ) : list<char>
    match cs
      Cons(c, rest) -> if c.int >= 0x40 && c.int <= 0x7E then rest else skip-csi(rest)
      Nil -> Nil
  fun skip-osc( cs : list<char> ) : list<char>
    match cs
      Cons('\x07', rest) -> rest
      Cons('\x1B', Cons('\\', rest)) -> rest
      Cons(_, rest) -> skip-osc(rest)
      Nil -> Nil
  fun go( cs : list<char>, acc : list<char> ) : list<char>
    match cs
      Cons('\x1B', Cons('[', rest)) -> go(pretend-decreasing(skip-csi(rest)), acc)
      Cons('\x1B', Cons(']', rest)) -> go(pretend-decreasing(skip-osc(rest)), acc)
      Cons('\x1B', Cons(_, rest)) -> go(rest, acc)
      Cons(c, rest) -> go(rest, Cons(c, acc))
      Nil -> acc.reverse
  go(s.list, []).string

// The width of `s` in columns, ignoring escape sequences (counting each
// character as one column).
pub fun visible-length( s : string ) : int
  s.strip-ansi.count

// ----------------------------------------------------------------------------
// Cursor and screen
// ----------------------------------------------------------------------------

// Move the cursor to `row` and `column` (counting from 1).
pub fun cursor-to( row : int, column : int ) : string
  "\x1B[" ++ row.show ++ ";" ++ column.show ++ "H"

pub fun cursor-up( n : int = 1 ) : string
  "\x1B[" ++ n.show ++ "A"

pub fun cursor-down( n : int = 1 ) : string
  "\x1B[" ++ n.show ++ "B"

pub fun cursor-forward( n : int = 1 ) : string
  "\x1B[" ++ n.show ++ "C"

pub fun cursor-back( n : int = 1 ) : string
  "\x1B[" ++ n.show ++ "D"

pub val hide-cursor = "\x1B[?25l"
pub val show-cursor = "\x1B[?25h"
// Clear the screen and move the cursor to the top left.
pub val clear-screen = "\x1B[2J\x1B[H"
// Clear the current line (and move the cursor to its start).
pub val clear-line = "\x1B[2K\r"
// Switch to the alternate screen (as full-screen programs do) and back.
pub val alternate-screen = "\x1B[?1049h"
pub val main-screen = "\x1B[?1049l"

// ----------------------------------------------------------------------------
// Keys
// ----------------------------------------------------------------------------

// A key press read in raw mode.
pub type key
  Char( c : char )          // a printable character
  Ctrl( c : char )          // Ctrl and a letter (`Ctrl('c')` for Ctrl-C), in lower case
  Enter
  Tab
  Backspace
  Escape
  Up
  Down
  Left
  Right
  Home
  End
  PageUp
  PageDown
  Insert
  Delete
  F( n : int )              // function keys F1 to F12
  Unknown( sequence : string )

pub fun key/show( k : key ) : string
  match k
    Char(c) -> "Char(" ++ c.show ++ ")"
    Ctrl(c) -> "Ctrl(" ++ c.show ++ ")"
    Enter -> "Enter"
    Tab -> "Tab"
    Backspace -> "Backspace"
    Escape -> "Escape"
    Up -> "Up"
    Down -> "Down"
    Left -> "Left"
    Right -> "Right"
    Home -> "Home"
    End -> "End"
    PageUp -> "PageUp"
    PageDown -> "PageDown"
    Insert -> "Insert"
    Delete -> "Delete"
    F(n) -> "F" ++ n.show
    Unknown(s) -> "Unknown(" ++ s.show ++ ")"

pub fun key/(==)( a : key, b : key ) : bool
  a.show == b.show

// The key presses in input read in raw mode (escape sequences of xterm and
// the Windows console).
pub fun parse-keys( s : string ) : list<key>
  fun csi( rest : list<char>, acc : list<char> ) : (key, list<char>)
    match rest
      Cons(c, more) | c.int >= 0x40 && c.int <= 0x7E ->
        val params = acc.reverse.string
        val k = match (params, c)
          ("", 'A') -> Up
          ("", 'B') -> Down
          ("", 'C') -> Right
          ("", 'D') -> Left
          ("", 'H') -> Home
          ("", 'F') -> End
          ("1", '~') -> Home
          ("7", '~') -> Home
          ("4", '~') -> End
          ("8", '~') -> End
          ("2", '~') -> Insert
          ("3", '~') -> Delete
          ("5", '~') -> PageUp
          ("6", '~') -> PageDown
          ("15", '~') -> F(5)
          ("17", '~') -> F(6)
          ("18", '~') -> F(7)
          ("19", '~') -> F(8)
          ("20", '~') -> F(9)
          ("21", '~') -> F(10)
          ("23", '~') -> F(11)
          ("24", '~') -> F(12)
          _ -> Unknown("\x1B[" ++ params ++ c.string)
        (k, more)
      Cons(c, more) -> csi(more, Cons(c, acc))
      Nil -> (Unknown("\x1B[" ++ acc.reverse.string), Nil)
  fun go( cs : list<char>, acc : list<key> ) : list<key>
    match cs
      Nil -> acc.reverse
      Cons('\x1B', Cons('[', rest)) ->
        val (k, more) = csi(rest, [])
        go(pretend-decreasing(more), Cons(k, acc))
      Cons('\x1B', Cons('O', Cons(c, rest))) ->
        val k = match c
          'P' -> F(1)
          'Q' -> F(2)
          'R' -> F(3)
          'S' -> F(4)
          'H' -> Home
          'F' -> End
          'A' -> Up
          'B' -> Down
          'C' -> Right
          'D' -> Left
          _ -> Unknown("\x1BO" ++ c.string)
        go(rest, Cons(k, acc))
      Cons('\x1B', rest) -> go(rest, Cons(Escape, acc))
      Cons('\r', Cons('\n', rest)) -> go(rest, Cons(Enter, acc))
      Cons('\r', rest) -> go(rest, Cons(Enter, acc))
      Cons('\n', rest) -> go(rest, Cons(Enter, acc))
      Cons('\t', rest) -> go(rest, Cons(Tab, acc))
      Cons(c, rest) | c.int == 127 || c.int == 8 -> go(rest, Cons(Backspace, acc))
      Cons(c, rest) | c.int >= 1 && c.int <= 26 -> go(rest, Cons(Ctrl((c.int + 96).char), acc))
      Cons(c, rest) | c.int < 32 -> go(rest, Cons(Unknown(c.string), acc))
      Cons(c, rest) -> go(rest, Cons(Char(c), acc))
  go(s.list, [])

// Read the next key presses from standard input (use in raw mode, see
// `with-raw-mode`); waits until at least one key is pressed. An empty list
// means the end of the input.
pub fun read-keys() : <console,exn> list<key>
  read-stdin-chunk(256).string.parse-keys
