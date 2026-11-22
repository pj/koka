/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/
#include <stdlib.h>

static kk_unit_t kk_os_set_env( kk_string_t name, kk_string_t value, kk_context_t* ctx ) {
  const char* n = kk_string_cbuf_borrow(name, NULL, ctx);
  const char* v = kk_string_cbuf_borrow(value, NULL, ctx);
  #if defined(_WIN32)
  _putenv_s(n, v);
  #else
  setenv(n, v, 1);
  #endif
  kk_string_drop(name, ctx);
  kk_string_drop(value, ctx);
  return kk_Unit;
}

static kk_unit_t kk_os_unset_env( kk_string_t name, kk_context_t* ctx ) {
  const char* n = kk_string_cbuf_borrow(name, NULL, ctx);
  #if defined(_WIN32)
  _putenv_s(n, "");   // an empty value removes the variable
  #else
  unsetenv(n);
  #endif
  kk_string_drop(name, ctx);
  return kk_Unit;
}

/*---------------------------------------------------------------------------
  System information
---------------------------------------------------------------------------*/
#if defined(_WIN32)
#include <windows.h>
#else
#include <unistd.h>
#include <pwd.h>
#include <sys/utsname.h>
#if defined(__APPLE__)
#include <sys/sysctl.h>
#endif
#endif

static kk_string_t kk_os_host_name( kk_context_t* ctx ) {
  char buf[256];
  buf[0] = 0;
  #if defined(_WIN32)
  DWORD n = (DWORD)sizeof(buf);
  if (!GetComputerNameA(buf, &n)) buf[0] = 0;
  #else
  if (gethostname(buf, sizeof(buf)) != 0) buf[0] = 0;
  #endif
  buf[sizeof(buf)-1] = 0;
  return kk_string_alloc_from_qutf8(buf, ctx);
}

static kk_string_t kk_os_user_name( kk_context_t* ctx ) {
  #if defined(_WIN32)
  const char* u = getenv("USERNAME");
  return kk_string_alloc_from_qutf8(u != NULL ? u : "", ctx);
  #else
  struct passwd* pw = getpwuid(geteuid());
  if (pw != NULL && pw->pw_name != NULL) return kk_string_alloc_from_qutf8(pw->pw_name, ctx);
  const char* u = getenv("USER");
  return kk_string_alloc_from_qutf8(u != NULL ? u : "", ctx);
  #endif
}

static kk_integer_t kk_os_process_id( kk_context_t* ctx ) {
  #if defined(_WIN32)
  return kk_integer_from_int64((int64_t)GetCurrentProcessId(), ctx);
  #else
  return kk_integer_from_int64((int64_t)getpid(), ctx);
  #endif
}

static kk_string_t kk_os_release( kk_context_t* ctx ) {
  #if defined(_WIN32)
  return kk_string_alloc_from_qutf8("", ctx);
  #else
  struct utsname u;
  if (uname(&u) != 0) return kk_string_alloc_from_qutf8("", ctx);
  return kk_string_alloc_from_qutf8(u.release, ctx);
  #endif
}

static kk_integer_t kk_os_total_memory( kk_context_t* ctx ) {
  int64_t total = 0;
  #if defined(_WIN32)
  MEMORYSTATUSEX st;
  st.dwLength = sizeof(st);
  if (GlobalMemoryStatusEx(&st)) total = (int64_t)st.ullTotalPhys;
  #elif defined(__APPLE__)
  int64_t mem = 0; size_t len = sizeof(mem);
  if (sysctlbyname("hw.memsize", &mem, &len, NULL, 0) == 0) total = mem;
  #elif defined(_SC_PHYS_PAGES) && defined(_SC_PAGE_SIZE)
  long pages = sysconf(_SC_PHYS_PAGES);
  long psize = sysconf(_SC_PAGE_SIZE);
  if (pages > 0 && psize > 0) total = (int64_t)pages * (int64_t)psize;
  #endif
  return kk_integer_from_int64(total, ctx);
}
