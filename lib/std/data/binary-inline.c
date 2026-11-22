/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/
// The IEEE 754 single precision bits of a double rounded to float, and back.
#include <string.h>

static int32_t kk_binary_float32_to_bits( double d, kk_context_t* ctx ) {
  float f = (float)d;
  int32_t i;
  memcpy(&i, &f, sizeof(i));
  return i;
}

static double kk_binary_float32_from_bits( int32_t i, kk_context_t* ctx ) {
  float f;
  memcpy(&f, &i, sizeof(f));
  return (double)f;
}
