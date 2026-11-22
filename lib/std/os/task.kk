/*---------------------------------------------------------------------------
  Copyright 2021-2021, Microsoft Research, Daan Leijen.

    This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/

/*
Experimental: Parallel tasks.

Note: very experimental and may not work as intended :-)
See ``test/bench/koka/binarytrees.kk`` for example usage.

On the JavaScript backend there are no threads: a task runs when it is
created, and `await` returns its result.
*/
module std/os/task

import std/num/int32
import std/core/undiv

extern import
  js file "task-inline.js"

// A `:promise<a>` can be `await`ed for a result.
abstract struct promise<a>
  promise : any

noinline extern unsafe_task( work : () -> a ) : any
  c "kk_task_schedule"
  js "_task_schedule"

noinline extern unsafe_await( p : any ) : a
  c "kk_promise_get"
  js "_task_await"

extern prim-task-set-default-concurrency( thread-count : ssize_t  ) : ioc ()
  c "kk_task_set_default_concurrency"
  js inline "$std_core_types.Unit"

pub fun task-set-default-concurrency( thread-count : int ) : ioc ()
  prim-task-set-default-concurrency( thread-count.ssize_t )


// Spark a pure computation in a separate thread of control.
pub noinline fun task( work : () -> a ) : promise<a>
  Promise( unsafe_task( work ) )

// Await the result of a promise.
pub fun await( p : promise<a> ) : a
  unsafe_await( p.promise )

// Await the result of a list of promises.
pub fun list/await( ps : list<promise<a>> ) : list<a>
  ps.map(await)

// Run a list of pure computations in parallel.
pub fun parallel( xs : list<() -> a> ) : list<a>
  xs.map( task ).await

// ---------------------------------------------------------
// Parallel collections
//
// The functions are pure (and total), so the work can be split among threads
// freely; each task gets a chunk of `chunk-size` elements (by default the
// list is split into at most 64 chunks). On JavaScript they run sequentially.

fun default-chunk( n : int, chunk-size : int ) : int
  if chunk-size > 0 then chunk-size else max(1, (n + 63) / 64)

fun chunks( xs : list<a>, size : int ) : list<list<a>>
  match xs
    Nil -> Nil
    _ ->
      val (front, rest) = xs.split(size)
      Cons(front, chunks(pretend-decreasing(rest), size))

// Apply `f` to every element in parallel; the results are in the same order.
pub fun par-map( xs : list<a>, f : a -> b, chunk-size : int = 0 ) : list<b>
  xs.chunks(default-chunk(xs.length, chunk-size)).map(fn(c) task(fn() c.map(f))).await.concat

// Apply `f` to every element of a vector in parallel.
pub fun vector/par-map( v : vector<a>, f : a -> b, chunk-size : int = 0 ) : vector<b>
  v.list.par-map(f, chunk-size).vector

// The elements for which `pred` holds, tested in parallel (in the same order).
pub fun par-filter( xs : list<a>, pred : a -> bool, chunk-size : int = 0 ) : list<a>
  xs.chunks(default-chunk(xs.length, chunk-size)).map(fn(c) task(fn() c.filter(pred))).await.concat

// Map every element with `f` and combine the results with `combine`, in
// parallel. `combine` must be associative and `zero` its identity (as `+`
// and 0); the order of the elements is kept, so `combine` need not be
// commutative.
pub fun par-map-reduce( xs : list<a>, f : a -> b, combine : (b, b) -> b, zero : b, chunk-size : int = 0 ) : b
  xs.chunks(default-chunk(xs.length, chunk-size))
    .map(fn(c) task(fn() c.foldl(zero, fn(acc, x) combine(acc, f(x)))))
    .await
    .foldl(zero, combine)

// Combine the elements with the associative `combine` (with identity `zero`) in parallel.
pub fun par-reduce( xs : list<a>, combine : (a, a) -> a, zero : a, chunk-size : int = 0 ) : a
  xs.par-map-reduce(fn(x) x, combine, zero, chunk-size)

// Does `pred` hold for any element? (All elements are tested.)
pub fun par-any( xs : list<a>, pred : a -> bool, chunk-size : int = 0 ) : bool
  xs.par-map-reduce(pred, fn(a, b) a || b, False, chunk-size)

// Does `pred` hold for all elements? (All elements are tested.)
pub fun par-all( xs : list<a>, pred : a -> bool, chunk-size : int = 0 ) : bool
  xs.par-map-reduce(pred, fn(a, b) a && b, True, chunk-size)


/*
noinline extern unsafe_task_n( count : ssize_t, stride : ssize_t, work : () -> pure a, combine : (a,a) -> a ) : pure any
  c "kk_task_schedule_n"

pub noinline fun taskn( count : int, stride : int, work : () -> pure a, combine : (a,a) -> total a ) : pure promise<a>
  Promise( unsafe_task_n( count.ssize_t, stride.ssize_t, work, combine ) )

*/

// ---------------------------------------------------------
// LVar's
// Note: currently unsafe in the pure effect!! needs work

abstract struct lvar<a>
  lv : any

noinline extern unsafe-lvar( init : a ) : any
  c "kk_lvar_alloc"
  js "_lvar_alloc"

noinline extern unsafe-put( lvar : any, x : a, monotonic-combine : (a,a) -> a ) : ()
  c "kk_lvar_put"
  js "_lvar_put"

noinline extern unsafe-get( lvar : any, bot : a, is-gte : (a,a) -> int32 ) : ndet a
  c "kk_lvar_get"
  js "_lvar_get"

pub noinline fun lvar( init : a ) : lvar<a>
  Lvar( unsafe-lvar(init) )

pub fun put( lvar : lvar<a>, x : a, monotonic-combine : (a,a) -> a ) : ()
  unsafe-put( lvar.lv, x, monotonic-combine )

pub fun get( lvar : lvar<a>, bot : a, is-gte: (a,a) -> bool ) : ndet a
  unsafe-get( lvar.lv, bot, fn(x,y){ if (is-gte(x,y)) then one else zero } )
