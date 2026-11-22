/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/
// Terminal size and raw mode (Node.js).
export function _term_size() {
  if (typeof process === 'undefined') return 0;
  for (const s of [process.stdout, process.stderr]) {
    if (s && s.isTTY && s.columns > 0) return s.columns * 65536 + (s.rows || 0);
  }
  return 0;
}

export function _term_set_raw( enable ) {
  if (typeof process === 'undefined' || !process.stdin || !process.stdin.isTTY || typeof process.stdin.setRawMode !== 'function') return false;
  process.stdin.setRawMode(enable);
  return true;
}
