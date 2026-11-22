/*---------------------------------------------------------------------------
  Copyright 2012-2024, Microsoft Research, Daan Leijen.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/

// Standard `:list` functions.
module std/core/list

import std/core/types
import std/core/undiv
import std/core/hnd
import std/core/exn
import std/core/char
import std/core/string
import std/core/int
import std/core/vector
import std/core/order


// Return the head of list if the list is not empty.
pub fbip fun maybe/head( xs : list<a> ) : maybe<a>
  match xs
    Cons(x) -> Just(x)
    _       -> Nothing

// Return the head of list with a default value in case the list is empty.
pub fbip fun head( xs : list<a>, default : a ) : a
  match xs
    Cons(x) -> x
    _       -> default

// Return the tail of list. Returns the empty list if `xs` is empty.
pub fbip fun tail( xs : list<a> ) : list<a>
  match xs
    Cons(_,xx) -> xx
    _          -> []

// Is the list empty?
pub fip fun is-empty( ^xs : list<a> ) : bool
  match xs
    Nil -> True
    _   -> False


// ----------------------------------------------------------------------------
// List functions
// ----------------------------------------------------------------------------

// Returns a singleton list.
pub fip(1) fun single(x)
  [x]

// Returns the length of a list.
pub fun length(xs)
  fun len(ys,acc)
    match ys
      Cons(_,yy) -> yy.len(acc+1)
      Nil        -> acc
  xs.len(0)

// Returns an integer list of increasing elements from `lo`  to `hi`
// (including both `lo`  and `hi` ).
// If `lo > hi`  the function returns the empty list.
pub fun range/list( lo: int, hi: int ) : total list<int>
  if lo <= hi
    then Cons( lo, list( pretend-decreasing(lo.inc), hi ) )
    else Nil

// Returns an integer list of increasing elements from `lo`  to `hi` with stride `stride`.
// If `lo > hi`  the function returns the empty list.
pub fun stride/list( lo: int, hi: int, stride : int ) : total list<int>
  if lo <= hi
    then Cons( lo, list(  pretend-decreasing(lo + stride), hi, stride ))
    else Nil

// Applies a function `f` to list of increasing elements from `lo`  to `hi`
// (including both `lo`  and `hi` ).
// If `lo > hi`  the function returns the empty list.
pub fun function/list( lo: int, hi: int, f : int -> e a ) : e list<a>
  if lo <= hi
    then Cons( f(lo), list( pretend-decreasing(lo.inc), hi, f ))
    else Nil

// Returns an integer list of increasing elements from `lo`  to `hi` with stride `stride`.
// If `lo > hi`  the function returns the empty list.
pub fun stridefunction/list( lo: int, hi: int, stride : int, f : int -> e a ) : e list<a>
  if lo <= hi
    then Cons( f(lo), list(  pretend-decreasing(lo + stride), hi, stride, f ))
    else Nil

// Create a list of characters from `lo`  to `hi`  (including `hi`).
pub fun char/list( lo : char, hi : char ) : total list<char>
  list(lo.int, hi.int).map( char )

// Element-wise list equality
pub fun (==)( xs : list<a>, ys : list<a>, ?(==) : (a,a) -> e bool ) : e bool
  match xs
    Cons(x,xx) -> match ys
                    Nil        -> False
                    Cons(y,yy) -> (x==y) && (xx==yy)
    Nil -> match ys
             Nil  -> True
             Cons -> False

// Order on lists
pub fun cmp( xs : list<a>, ys : list<a>, ?cmp : (a,a) -> e order ) : e order
  match xs
    Cons(x,xx) -> match ys
                    Nil        -> Gt
                    Cons(y,yy) -> match cmp(x,y)
                                    Eq -> cmp(xx,yy)
                                    lg -> lg
    Nil -> match ys
             Nil  -> Eq
             Cons -> Lt

// Order2 on lists
pub fun order2(xs : list<a>, ys: list<a>, ^?order2: (a, a) -> e order2<a>): e order2<list<a>>
  match xs
    Nil -> match ys
      Nil -> Eq2(Nil)
      ys' -> Lt2(Nil, ys')
    Cons(x,xx) ->
      match ys
        Nil -> Gt2(Nil, Cons(x,xx))
        Cons(y,yy) ->
          match order2(x,y)
            Eq2(z) ->
              match order2(xx,yy)
                Eq2(zz) -> Eq2(Cons(z,zz))
                Lt2(xx', yy') -> Lt2(Cons(z,xx'), Cons(z,yy'))
                Gt2(yy', xx') -> Gt2(Cons(z,yy'), Cons(z,xx'))
            Lt2(x',y') -> Lt2(Cons(x',xx), Cons(y',yy))
            Gt2(y',x') -> Gt2(Cons(y',yy), Cons(x',xx))

// Show a list
pub fun show( xs : list<a>, ?show : a -> e string ) : e string
  "[" ++ xs.map(show).join(",") ++ "]"


// _deprecated_, use `list/show` instead.
pub fun show-list( xs : list<a>, show-elem : (a) -> e string ) : e string
  show(xs,?show=show-elem)



// Zip two lists together by pairing the corresponding elements.
// The returned list is only as long as the smallest input list.
pub fbip fun zip( xs : list<a>, ys : list<b> ) : list<(a,b)>
  match xs
    Cons(x,xx) -> match ys
      Cons(y,yy) -> Cons((x,y),zip(xx,yy))
      Nil        -> Nil
    Nil -> Nil

// Zip two lists together by apply a function `f` to all corresponding elements.
// The returned list is only as long as the smallest input list.
pub fbip fun zipwith( xs : list<a>, ys :list<b>, ^f : (a,b) -> e c ) : e list<c>
  match xs
    Cons(x,xx) -> match ys
      Cons(y,yy) -> Cons(f(x,y),zipwith(xx,yy,f))
      Nil -> Nil
    _ -> Nil

// Zip two lists together by apply a function `f` to all corresponding elements
// and their index in the list.
// The returned list is only as long as the smallest input list.
pub fbip fun zipwith-indexed( xs0 : list<a>, ys0 :list<b>, ^f : (int,a,b) -> e c ) : e list<c>
  zipwith-iter(0,xs0,ys0,f)

fbip fun zipwith-iter( i, xs, ys, ^f )
  match xs
    Cons(x,xx) -> match ys
      Cons(y,yy) -> Cons(f(i,x,y),zipwith-iter(i+1,xx,yy,f))
      Nil -> Nil
    Nil -> Nil

// Unzip a list of pairs into two lists
pub fun unzip( xs : list<(a,b)> ) : (list<a>,list<b>)
  fun iter( ys, acc1, acc2 )
    match ys
      Cons((x,y),xx) -> iter(xx,acc1 ++ ctx Cons(x,hole),acc2 ++ ctx Cons(y,hole))
      Nil            -> (acc1 ++. Nil,acc2 ++. Nil)
  iter(xs,ctx hole,ctx hole)

// Unzip a list of triples into three lists
pub fun unzip3( xs : list<(a,b,c)>) : (list<a>,list<b>,list<c>)
  fun iter( ys, acc1, acc2, acc3 )
    match ys
      Cons((x,y,z),xx) -> iter(xx,acc1 ++ ctx Cons(x,hole),acc2 ++ ctx Cons(y,hole),acc3 ++ ctx Cons(z,hole))
      Nil            -> (acc1 ++. Nil,acc2 ++. Nil,acc3 ++. Nil)
  iter(xs,ctx hole,ctx hole,ctx hole)

// Unzip a list of quadruples into four lists
pub fun unzip4( xs : list<(a,b,c,d)>) : (list<a>,list<b>,list<c>,list<d>)
  fun iter( ys, acc1, acc2, acc3, acc4 )
    match ys
      Cons((x,y,z,w),xx) -> iter(xx,acc1 ++ ctx Cons(x,hole),acc2 ++ ctx Cons(y,hole),acc3 ++ ctx Cons(z,hole),acc4 ++ ctx Cons(w,hole))
      Nil            -> (acc1 ++. Nil,acc2 ++. Nil,acc3 ++. Nil,acc4 ++. Nil)
  iter(xs,ctx hole,ctx hole,ctx hole,ctx hole)

// Take the first `n` elements of a list (or fewer if the list is shorter than `n`)
pub fun take( xs : list<a>, n : int ) : list<a>
  match xs
    Cons(x,xx) | n > 0 -> Cons(x, take(xx, n - 1))
    _ -> Nil

// Drop the first `n` elements of a list (or fewer if the list is shorter than `n`)
pub fun drop( xs : list<a>, n : int ) : list<a>
  match xs
    Cons(_,xx) | n > 0 -> drop(xx, n - 1)
    _ -> xs

// Apply a function `f` to each element of the input list in sequence.
pub fip fun map(xs : list<a>, ^f : a -> e b) : e list<b>
  match xs
    Cons(x,xx) -> Cons(f(x), xx.map(f))
    Nil -> Nil

// Apply a function `f` to each element of the input list in sequence where takes
// both the index of the current element and the element itself as arguments.
pub fun map-indexed(xs : list<a>, f : (idx : int, value : a) -> e b) : e list<b>
  fun map-idx(ys,i)
    match ys
      Cons(y,yy) -> Cons(f(i,y), map-idx(yy,i+1))
      Nil -> Nil
  map-idx(xs,0)

// Apply a function `f` to each element of the input list in sequence where `f` takes
// both the current element and the tail list as arguments.
pub fun map-peek(xs : list<a>, f : (value : a, rest : list<a>) -> e b) : e list<b>
  fun mappeek(ys)
    match ys
      Cons(y,yy) -> Cons(f(y,yy), yy.mappeek)
      Nil -> Nil
  mappeek(xs)

// Apply a function `f` to each element of the input list in sequence where takes
// both the index of the current element, the element itself, and the tail list as arguments.
pub fun map-indexed-peek(xs : list<a>, f : (idx : int, value : a, rest : list<a> ) -> e b) : e list<b>
  fun mapidx(ys,i)
    match ys
      Cons(y,yy) -> Cons(f(i,y,yy), mapidx(yy,i+1))
      Nil -> Nil
  mapidx(xs,0)

// Reverse a list.
pub fip fun reverse(xs : list<a>) : list<a>
  reverse-append( xs, Nil )

// Efficiently reverse a list `xs` and append it to `tl`:
// `reverse-append(xs,tl) == reverse(xs) ++ tl
pub fip fun reverse-append( xs : list<a>, tl : list<a> ) : list<a>
  reverse-acc(tl,xs)

fip fun reverse-acc(acc : list<a>, ys : list<a> ) : list<a>
    match ys
      Cons(x,xx) -> reverse-acc(Cons(x,acc),xx)
      _          -> acc

// Append two lists.
pub fip fun (++)(xs : list<a>, ys : list<a> ) : list<a>
  append(xs,ys)

// Append two lists.
pub fip fun append(xs : list<a>, ys : list<a> ) : list<a>
  match xs
    Cons(x,xx) -> Cons(x,append(xx,ys))
    Nil -> ys

// Fold a list from the right, i.e. `foldr([1,2],0,(+)) == 1+(2+0)`
// Note, `foldr` is less efficient than `foldl` as it reverses the list first.
pub fun foldr(xs : list<a>, z : b, f : (a, b) -> e b) : e b
  xs.reverse.foldl(z) fn(x,y) f(y,x)

// Fold a list from the left, i.e. `foldl([1,2],0,(+)) == (0+1)+2`
// Since `foldl` is tail recursive, it is preferred over `foldr` when using an associative function `f`
pub fun foldl(xs : list<a>, z : b, f : (b, a) -> e b) : e b
  match xs
    Cons(x,xx) -> foldl(xx,f(z,x),f)
    Nil        -> z

pub fun foldl1(xs : list<a>, f : (a,a) -> <exn|e> a) : <exn|e> a
  match xs
    Cons(x,xx) -> xx.foldl(x,f)
    Nil        -> throw("unexpected Nil in std/core/foldl1")

pub fun foldr1(xs : list<a>, f : (a,a) -> <exn|e> a) : <exn|e> a
  xs.reverse.foldl1(f)

// Create a list of `n` repeated elements `x`
pub fun replicate( x : a, n : int ) : list<a>
  if n > 0
   then Cons(x, replicate(x,pretend-decreasing(n.dec)))
   else Nil

// split a list at position `n`
pub fun split( xs : list<a>, n : int ) : (list<a>, list<a>)
  (xs.take(n), xs.drop(n))

pub fun span( xs : list<a>, predicate : a -> e bool ) : e (list<a>,list<a>)
  fun span-acc( ys, acc )
    match ys
      Cons(y,yy) -> if y.predicate then yy.span-acc(acc ++ ctx Cons(y, hole)) else (acc ++. [],ys)
      _ -> (acc ++. [], ys)
  xs.span-acc( ctx hole )

// Keep only those initial elements that satisfy `predicate`
pub fun take-while( xs : list<a>, predicate : a -> e bool ) : e list<a>
  match xs
    Cons(x,xx) -> if x.predicate then Cons(x, xx.take-while(predicate) ) else Nil
    Nil -> Nil

// Drop all initial elements that satisfy `predicate`
pub fun drop-while( xs : list<a>, predicate : a -> e bool ) : e list<a>
  match xs
    Cons(x,xx) -> if x.predicate then xx.drop-while(predicate) else xs
    Nil -> Nil

// Retain only those elements of a list that satisfy the given predicate `pred`.
// For example: `filter([1,2,3],odd?) == [1,3]`
pub fun filter( xs : list<a>, pred : a -> e bool ) : e list<a>
  match xs
    Cons(x,xx) -> if pred(x) then Cons(x,xx.filter(pred)) else xx.filter(pred)
    Nil -> Nil

// Remove those elements of a list that satisfy the given predicate `pred`.
// For example: `remove([1,2,3],odd?) == [2]`
pub fun remove( xs : list<a>, pred : a -> e bool ) : e list<a>
  xs.filter( fn(x) !pred(x) )

// Partition a list in two lists where the first list contains
// those elements that satisfy the given predicate `pred`.
// For example: `partition([1,2,3],odd?) == ([1,3],[2])`
pub fun partition( xs : list<a>, ^pred : a -> e bool ) : e (list<a>,list<a>)
  partition-acc(xs, pred, ctx hole, ctx hole)

fun partition-acc(xs : list<a>, ^pred : a -> e bool, acc1 : ctx<list<a>>, acc2 : ctx<list<a>>): e (list<a>, list<a>)
  match xs
    Nil -> (acc1 ++. Nil, acc2 ++. Nil)
    Cons(x,xx) -> if pred(x)
      then partition-acc(xx,pred,acc1 ++ ctx Cons(x,hole),acc2)
      else partition-acc(xx,pred,acc1,acc2 ++ ctx Cons(x,hole))

// Partition a list in two lists where the first list contains
// those elements that satisfy the given predicate `pred`.
// For example: `partition([1,2,3],fn(i) if i.is-odd then Left(i.show) else Right(-i)) == (["1","3"],[-2])`
pub fun partition-map( xs : list<a>, ^pred : a -> e either<b,c> ) : e (list<b>,list<c>)
  partition-map-acc(xs, pred, ctx hole, ctx hole)

fun partition-map-acc(xs : list<a>, ^pred : a -> e either<b,c>, acc1 : ctx<list<b>>, acc2 : ctx<list<c>>): e (list<b>, list<c>)
  match xs
    Nil -> (acc1 ++. Nil, acc2 ++. Nil)
    Cons(x,xx) -> match pred(x)
      Left(y)  -> partition-map-acc(xx,pred,acc1 ++ ctx Cons(y,hole),acc2)
      Right(z) -> partition-map-acc(xx,pred,acc1,acc2 ++ ctx Cons(z,hole))

// Retain only those elements of a list that satisfy the given predicate `pred`.
// For example: `filterMap([1,2,3],fn(i) { if i.odd? then Nothing else Just(i*i) }) == [4]`
pub fun filter-map( xs : list<a>, pred : a -> e maybe<b> ) : e list<b>
  match xs
    Nil -> Nil
    Cons(x,xx) -> match pred(x)
      Nothing -> xx.filter-map(pred)
      Just(y) -> Cons(y,xx.filter-map(pred))

// Find the first element satisfying some predicate
pub fun find( xs : list<a>, pred : a -> e bool ) : e maybe<a>
  xs.foreach-while fn(x)
    if pred(x) then Just(x) else Nothing

// Find the first element satisfying some predicate and return it.
pub fun find-maybe( xs : list<a>, pred : a -> e maybe<b> ) : e maybe<b>
  xs.foreach-while(pred)

// Lookup the first element satisfying some predicate
pub fun lookup( xs : list<(a,b)>, pred : a -> e bool ) : e maybe<b>
  xs.foreach-while fn(kv)
    if pred(kv.fst) then Just(kv.snd) else Nothing

// Check if the list has a particular element `y`
pub fun contains( xs : list<a>, y : a, ?(==) : (a,a) -> bool) : bool
  match xs
    Cons(x,xx) -> if x==y then True else xx.contains(y)
    Nil        -> False

// Convert a `:maybe` type to a list type.
pub fun maybe/list( m : maybe<a> ) : list<a>
  match m
    Nothing -> Nil
    Just(x) -> Cons(x,Nil)

fun index-of-acc( xs : list<a>, pred : a -> e bool, idx : int ) : e int
  match xs
    Cons(x,xx) -> if pred(x) then idx else index-of-acc(xx,pred,idx+1)
    Nil        -> -1


// Returns the index of the first element where `pred` holds, or `-1` if no such element exists.
pub fun index-of( xs : list<a>, pred : a -> e bool ) : e int
  index-of-acc( xs, pred, 0 )

// Invoke `action` for each element of a list
pub fun foreach( xs : list<a>, action : (a) -> e () ) : e ()
  match xs
    Cons(x,xx) -> { action(x); xx.foreach(action) }
    Nil        -> ()

// Invoke `action` for each element of a list while `action` return `Nothing`
pub fun foreach-while( xs : list<a>, action : (a) -> e maybe<b> ) : e maybe<b>
  match xs
    Nil        -> Nothing
    Cons(x,xx) ->
      match action(x)
        Nothing -> xx.foreach-while(action)
        just    -> just

// Invoke `action` on each element of a list while `action` returns `Just`
pub fun map-while( xs : list<a>, action : (a) -> e maybe<b> ) : e list<b>
  match xs
    Nil        -> Nil
    Cons(x,xx) ->
      match action(x)
        Just(y) -> Cons(y,xx.map-while(action))
        Nothing -> Nil


// Invoke `action` for each element of a list, passing also the position of the element.
pub fun foreach-indexed( xs : list<a>, action : (int,a) -> e () ) : e ()
  var i := 0
  xs.foreach fn(x)
    val j = i // don't dereference `i` inside the inject
    action(j,x)
    i := i+1

// Insert a separator `sep`  between all elements of a list `xs` .
pub fun intersperse( xs : list<a>, sep : a ) : list<a>
  fun before(ys)
    match ys
      Cons(y,yy) -> Cons(sep,Cons(y,before(yy)))
      Nil        -> Nil
  match xs
    Cons(x,xx)  -> Cons(x, xx.before)
    Nil         -> Nil

// Concatenate all strings in a list
fun joinsep( xs : list<string>, sep : string ) : string
  match xs
    Nil                 -> ""
    Cons(x,Nil)         -> x
    Cons(x,Cons(y,Nil)) | sep.is-empty -> x ++ y
    _                   -> xs.vector.join(sep)

// Concatenate all strings in a list
pub fun concat/join( xs : list<string> ) : string
  match xs
    Nil                 -> ""
    Cons(x,Nil)         -> x
    Cons(x,Cons(y,Nil)) -> x ++ y
    _                   -> xs.vector.join()

// Concatenate all strings in a list using a specific separator
pub fun joinsep/join( xs : list<string>, sep : string ) : string
  xs.joinsep(sep)

// Concatenate all strings in a list in reverse order
pub fun reverse-join( xs : list<string> ) : string
  xs.reverse.join

// Append `end` to each string in the list `xs` and join them all together.\
// `join-end([],end) === ""`\
// `join-end(["a","b"],"/") === "a/b/"`
pub fun join-end( xs : list<string>, end : string) : string
  match xs
    Nil -> ""
    _   -> xs.joinsep(end) ++ end

// Concatenate all lists in a list (e.g. flatten the list). (tail-recursive)
pub fun concat( xss : list<list<a>> ) : list<a>
  fun concat-pre( ys : list<a>, zss : list<list<a>> ) : list<a>
    match ys
      Cons(y,yy) -> Cons(y,concat-pre(yy,zss))
      Nil -> match zss
        Cons(zs,zzs) -> concat-pre(zs,zzs)
        Nil -> Nil
  concat-pre([],xss)

// Concatenate the result lists from applying a function to all elements.
pub fun flatmap( xs: list<a>, f : a -> e list<b> ) : e list<b>
  fun flatmap-pre( ys, zs )
    match ys
      Cons(y,yy) -> Cons(y,flatmap-pre(yy,zs))
      Nil -> match zs
        Cons(z,zz) -> flatmap-pre(f(z),zz)
        Nil -> Nil
  flatmap-pre([],xs)

// Concatenate the `Just` result elements from applying a function to all elements.
pub fun flatmap-maybe( xs : list<a>, f : a -> e maybe<b> ) : e list<b>
  match xs
    Cons(x,xx) -> match f(x)
      Just(y) -> Cons(y, xx.flatmap-maybe(f))
      Nothing -> xx.flatmap-maybe(f)
    Nil -> Nil

// Concatenate a list of `:maybe` values
pub fun concat-maybe( xs : list<maybe<a>> ) : list<a>
  match xs
    Cons(x,xx) -> match x
      Just(y) -> Cons(y, xx.concat-maybe)
      Nothing -> xx.concat-maybe
    Nil -> Nil

// Return the last element of a list (or `Nothing` for the empty list)
pub fun last( xs : list<a> ) : maybe<a>
  match xs
    Cons(x,Nil) -> Just(x)
    Cons(_,xx)  -> last(xx)
    Nil         -> Nothing

// Return the list without its last element.
// Return an empty list for an empty list.
pub fun init( xs : list<a> ) : list<a>
  match xs
    Cons(x, xx as Cons) -> Cons(x,init(xx))
    _ -> Nil

// Return the prefix of list and its last element.
pub fun split-last( xs : list<a>, acc : ctx<list<a>> = ctx hole ) : maybe2<list<a>,a>
  match xs
    Cons(x, xx as Cons) -> split-last(xx, acc ++ ctx Cons(x,hole) )
    Cons(x,Nil) -> Just2(acc ++. Nil, x)
    Nil         -> Nothing2

// Get (zero-based) element `n`  of a list. Return a `:maybe` type.
pub fun @index( xs : list<a>, n : int ) : maybe<a>
  match xs
    Cons(x,xx) -> if n>0 then xx[n - 1]   // == @index(xx,n-1)
                  elif n==0 then Just(x)
                  else Nothing
    Nil -> Nothing

// Do all elements satisfy a predicate ?
pub fun all( xs : list<a>, predicate : a -> e bool ) : e bool
  match xs
    Cons(x,xx) -> if predicate(x) then xx.all(predicate) else False
    Nil -> True

// Are there any elements in a list that satisfy a predicate ?
pub fun any( xs : list<a>, predicate : a -> e bool ) : e bool
  match xs
    Cons(x,xx) -> if predicate(x) then True else xx.any(predicate)
    Nil -> False

// Return the sum of a list of integers
pub fun sum( xs : list<int> ) : int
  xs.foldl( 0, fn(x,y) { x + y } )

// Returns the smallest element of a list of integers (or `default` (=`0`) for the empty list)
pub fun minimum( xs : list<int>, default : int = 0 ) : int
  match xs
    Nil -> default
    Cons(x,xx) -> xx.foldl( x, min )

// Returns the largest element of a list of integers (or `default` (=`0`) for the empty list)
pub fun maximum( xs : list<int>, default : int = 0 ) : int
  match xs
    Nil -> default
    Cons(x,xx) -> xx.foldl( x, max )


// Split a string into a list of lines
pub fun lines( s : string ) : list<string>
  s.split("\n")

// Join a list of strings with newlines
pub fun unlines( xs : list<string> ) : string
  xs.join("\n")

// Apply a function `f` to each character in a string
pub fun string/map( s : string, f : char -> e char ) : e string
  s.list.map(f).string // todo: optimize



// ----------------------------------------------------------------------------
// Sorting
// ----------------------------------------------------------------------------

// Sort a list using the implicit `?cmp` comparison.
// The sort is _stable_ (equal elements keep their original order) and runs in _O(n log n)_.
// It is a natural merge sort that also runs in _O(n)_ on lists that are already
// (reverse) sorted.
//
// `[3,1,2].sort == [1,2,3]`
pub fun sort( xs : list<a>, ^?cmp : (a,a) -> e order ) : e list<a>
  merge-all(sort-runs(xs))

// Sort a list using an explicit comparison function `cmp`.
pub fun sort-by( xs : list<a>, cmp : (a,a) -> e order ) : e list<a>
  xs.sort(?cmp=cmp)

// Sort a list on a key computed by `key`; the key is computed once per element.
// `["bb","a","ccc"].sort-on(length) == ["a","bb","ccc"]`
pub fun sort-on( xs : list<a>, key : a -> e b, ^?cmp : (b,b) -> e order ) : e list<a>
  xs.map(fn(x) (key(x),x)).sort(?cmp=fn(p,q) cmp(p.fst,q.fst)).map(snd)

// Sort a list in descending order.
pub fun sort-desc( xs : list<a>, ^?cmp : (a,a) -> e order ) : e list<a>
  xs.sort(?cmp=fn(x,y) cmp(y,x))

// Is the list sorted (in ascending order) according to `?cmp`?
pub fun is-sorted( xs : list<a>, ^?cmp : (a,a) -> e order ) : e bool
  match xs
    Cons(x,xx as Cons(y)) -> if cmp(x,y) == Gt then False else is-sorted(xx)
    _ -> True

// Merge two sorted lists into one sorted list (stable: elements of `xs` go first on ties).
pub fun merge( xs : list<a>, ys : list<a>, ^?cmp : (a,a) -> e order ) : e list<a>
  match xs
    Nil -> ys
    Cons(x,xx) -> match ys
      Nil -> xs
      Cons(y,yy) ->
        if cmp(x,y) == Gt then Cons(y, merge(xs, pretend-decreasing(yy)))
                          else Cons(x, merge(pretend-decreasing(xx), ys))

// Remove adjacent duplicates (use after `sort` to remove all duplicates).
// `[1,1,2,3,3,3,1].dedup == [1,2,3,1]`
pub fun dedup( xs : list<a>, ^?(==) : (a,a) -> e bool ) : e list<a>
  match xs
    Cons(x,xx) -> Cons(x, dedup(pretend-decreasing(xx.drop-while(fn(y) x == y))))
    Nil -> Nil

// Group adjacent elements that are equal (according to `?(==)`).
// `[1,1,2,3,3].group == [[1,1],[2],[3,3]]`
pub fun group( xs : list<a>, ^?(==) : (a,a) -> e bool ) : e list<list<a>>
  match xs
    Cons(x,xx) ->
      val (same,rest) = xx.span(fn(y) x == y)
      Cons(Cons(x,same), group(pretend-decreasing(rest)))
    Nil -> Nil

// Group adjacent elements for which `same` holds with the first element of the group.
pub fun group-by( xs : list<a>, same : (a,a) -> e bool ) : e list<list<a>>
  xs.group(?(==)=same)

// Split a list into maximal ascending runs (strictly descending runs are reversed).
fun sort-runs( xs : list<a>, ^?cmp : (a,a) -> e order ) : e list<list<a>>
  match xs
    Cons(a, Cons(b, xx)) ->
      val (run,rest) = if cmp(a,b) == Gt then sort-descending(b, [a], xx)
                                         else sort-ascending(b, [a], xx)
      Cons(run, sort-runs(pretend-decreasing(rest)))
    Cons(_, Nil) -> [xs]
    Nil -> []

// `acc` is the run so far in reverse order, `a` is the last element of the run
fun sort-ascending( a : a, acc : list<a>, xs : list<a>, ^?cmp : (a,a) -> e order ) : e (list<a>,list<a>)
  match xs
    Cons(b, xx) -> if cmp(a,b) != Gt then sort-ascending(b, Cons(a,acc), xx)
                          else (Cons(a,acc).reverse, xs)
    _ -> (Cons(a,acc).reverse, Nil)

// strictly descending only, to keep the sort stable
fun sort-descending( a : a, acc : list<a>, xs : list<a>, ^?cmp : (a,a) -> e order ) : e (list<a>,list<a>)
  match xs
    Cons(b, xx) -> if cmp(a,b) == Gt then sort-descending(b, Cons(a,acc), xx)
                          else (Cons(a,acc), xs)
    _ -> (Cons(a,acc), Nil)

fun merge-all( runs : list<list<a>>, ^?cmp : (a,a) -> e order ) : e list<a>
  match runs
    Cons(r, Nil) -> r
    Nil -> Nil
    _ -> merge-all(pretend-decreasing(merge-pairs(runs)))

fun merge-pairs( runs : list<list<a>>, ^?cmp : (a,a) -> e order ) : e list<list<a>>
  match runs
    Cons(a, Cons(b, rest)) -> Cons(merge(a,b), merge-pairs(rest))
    _ -> runs

// Sort a vector using the implicit `?cmp` comparison (stable).
pub fun vector/sort( v : vector<a>, ^?cmp : (a,a) -> e order ) : e vector<a>
  v.list.sort.vector

// Sort a vector using an explicit comparison function (stable).
pub fun vector/sort-by( v : vector<a>, cmp : (a,a) -> e order ) : e vector<a>
  v.list.sort(?cmp=cmp).vector

// The first index `i` in `v` where `pred(v[i])` is `False`, assuming `pred`
// holds for a prefix of `v` and not after it (`v.length` if it holds for all).
// Takes O(log n) steps.
pub fun vector/partition-point( v : vector<a>, pred : a -> e bool ) : e int
  fun go( lo : int, hi : int )
    if lo >= hi then lo
    else
      val mid = (lo + hi) / 2
      val holds = match v.at(mid)
        Just(x) -> pred(x)
        Nothing -> False
      if holds then go(pretend-decreasing(mid + 1), hi) else go(lo, pretend-decreasing(mid))
  go(0, v.length)

// The first index in the sorted vector `v` whose element is not less than `x`
// (where `x` would be inserted to keep `v` sorted, before equal elements).
pub fun vector/lower-bound( v : vector<a>, x : a, ^?cmp : (a,a) -> e order ) : e int
  v.partition-point(fn(y) cmp(y, x) == Lt)

// The first index in the sorted vector `v` whose element is greater than `x`
// (where `x` would be inserted to keep `v` sorted, after equal elements).
pub fun vector/upper-bound( v : vector<a>, x : a, ^?cmp : (a,a) -> e order ) : e int
  v.partition-point(fn(y) cmp(y, x) != Gt)

// Search the sorted vector `v` for `x`: `Just(i)` with the index of an equal
// element (the first one), or `Nothing`. Takes O(log n) comparisons.
pub fun vector/binary-search( v : vector<a>, x : a, ^?cmp : (a,a) -> e order ) : e maybe<int>
  val i = v.lower-bound(x)
  match v.at(i)
    Just(y) -> if cmp(y, x) == Eq then Just(i) else Nothing
    Nothing -> Nothing

// Search a sorted vector with a comparison of each element against the
// target (`Lt` if the element comes before it): `Just(i)` with the index of
// the first element that compares `Eq`, or `Nothing`.
pub fun vector/binary-search-by( v : vector<a>, compare : a -> e order ) : e maybe<int>
  val i = v.partition-point(fn(y) compare(y) == Lt)
  match v.at(i)
    Just(y) -> if compare(y) == Eq then Just(i) else Nothing
    Nothing -> Nothing

// Binary search in a sorted list (see `vector/binary-search`); the list is
// converted to a vector first, so this takes O(n) time.
pub fun list/binary-search( xs : list<a>, x : a, ^?cmp : (a,a) -> e order ) : e maybe<int>
  xs.vector.binary-search(x)
