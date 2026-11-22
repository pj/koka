/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/
// Terminal size, raw mode, and ANSI escape processing on Windows.
#if defined(_WIN32)
#include <windows.h>
#include <io.h>
#else
#include <unistd.h>
#include <termios.h>
#include <sys/ioctl.h>
#endif

// The size of the terminal of standard output (or error) as columns * 65536 + rows; 0 if unknown.
static kk_integer_t kk_term_size( kk_context_t* ctx ) {
  #if defined(_WIN32)
  CONSOLE_SCREEN_BUFFER_INFO info;
  HANDLE hs[2] = { GetStdHandle(STD_OUTPUT_HANDLE), GetStdHandle(STD_ERROR_HANDLE) };
  for (int i = 0; i < 2; i++) {
    if (hs[i] != INVALID_HANDLE_VALUE && GetConsoleScreenBufferInfo(hs[i], &info)) {
      const int cols = info.srWindow.Right - info.srWindow.Left + 1;
      const int rows = info.srWindow.Bottom - info.srWindow.Top + 1;
      return kk_integer_from_int64((int64_t)cols * 65536 + rows, ctx);
    }
  }
  return kk_integer_from_small(0);
  #else
  struct winsize ws;
  const int fds[2] = { 1, 2 };
  for (int i = 0; i < 2; i++) {
    if (ioctl(fds[i], TIOCGWINSZ, &ws) == 0 && ws.ws_col > 0) {
      return kk_integer_from_int64((int64_t)ws.ws_col * 65536 + ws.ws_row, ctx);
    }
  }
  return kk_integer_from_small(0);
  #endif
}

#if defined(_WIN32)
static DWORD kk_term_saved_mode;
#else
static struct termios kk_term_saved;
#endif
static bool kk_term_is_raw = false;

// Switch standard input to raw mode (`enable`) or back; false if it is not a terminal.
static bool kk_term_set_raw( bool enable, kk_context_t* ctx ) {
  #if defined(_WIN32)
  HANDLE h = GetStdHandle(STD_INPUT_HANDLE);
  DWORD mode;
  if (h == INVALID_HANDLE_VALUE || !GetConsoleMode(h, &mode)) return false;
  if (enable) {
    if (!kk_term_is_raw) kk_term_saved_mode = mode;
    mode &= ~(DWORD)(ENABLE_LINE_INPUT | ENABLE_ECHO_INPUT | ENABLE_PROCESSED_INPUT);
    mode |= 0x0200;  // ENABLE_VIRTUAL_TERMINAL_INPUT: arrow keys as escape sequences
    if (!SetConsoleMode(h, mode)) return false;
    kk_term_is_raw = true;
  }
  else if (kk_term_is_raw) {
    SetConsoleMode(h, kk_term_saved_mode);
    kk_term_is_raw = false;
  }
  return true;
  #else
  if (!isatty(0)) return false;
  if (enable) {
    struct termios t;
    if (tcgetattr(0, &t) != 0) return false;
    if (!kk_term_is_raw) kk_term_saved = t;
    t.c_iflag &= ~(tcflag_t)(BRKINT | ICRNL | INPCK | ISTRIP | IXON);
    t.c_cflag |= CS8;
    t.c_lflag &= ~(tcflag_t)(ECHO | ICANON | IEXTEN | ISIG);
    t.c_cc[VMIN] = 1;
    t.c_cc[VTIME] = 0;
    if (tcsetattr(0, TCSAFLUSH, &t) != 0) return false;
    kk_term_is_raw = true;
  }
  else if (kk_term_is_raw) {
    tcsetattr(0, TCSAFLUSH, &kk_term_saved);
    kk_term_is_raw = false;
  }
  return true;
  #endif
}

// Let the Windows console interpret ANSI escape sequences on standard output (true elsewhere).
static bool kk_term_enable_ansi( kk_context_t* ctx ) {
  #if defined(_WIN32)
  HANDLE h = GetStdHandle(STD_OUTPUT_HANDLE);
  DWORD mode;
  if (h == INVALID_HANDLE_VALUE || !GetConsoleMode(h, &mode)) return false;
  return (SetConsoleMode(h, mode | 0x0004 /* ENABLE_VIRTUAL_TERMINAL_PROCESSING */) != 0);
  #else
  return true;
  #endif
}
