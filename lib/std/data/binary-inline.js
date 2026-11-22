/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/
// The IEEE 754 single precision bits of a double rounded to float, and back.
const _binary_view = new DataView(new ArrayBuffer(4));

export function _binary_float32_to_bits(d) {
  _binary_view.setFloat32(0, d);
  return _binary_view.getInt32(0);
}

export function _binary_float32_from_bits(i) {
  _binary_view.setInt32(0, i);
  return _binary_view.getFloat32(0);
}
