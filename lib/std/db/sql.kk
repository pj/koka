/*---------------------------------------------------------------------------
  Copyright 2026, Koka contributors.

  This is free software; you can redistribute it and/or modify it under the
  terms of the Apache License, Version 2.0. A copy of the License can be
  found in the LICENSE file at the root of this distribution.
---------------------------------------------------------------------------*/

/* A database interface that does not depend on the database: values,
   result rows, and the `:sql-db` effect, which drivers handle.

   ```
   import std/db/sql
   import std/db/sqlite

   fun count-people() : <sql-db,exn> int
     match sql-query-value("select count(*) from person")
       Just(SqlInt(n)) -> n
       _ -> 0

   fun main()
     with with-sqlite(":memory:")
     sql-exec("create table person(name text)")
     sql-transaction
       sql-execute("insert into person(name) values (?)", ["ada".sql])
     println(count-people())
   ```

   Code written with `sql-db` works with any driver: a driver handles the
   effect for a connection (`with-sqlite` for SQLite). The SQL text and its
   parameter syntax are the database's own (SQLite uses `?`); parameters are
   always passed separately, never pasted into the SQL. SQL errors are
   raised as exceptions where the operation is used.

   A driver handles the effect with `handle-sql-db`, from functions that run
   a script, run a statement, and run a query.
*/
module std/db/sql

import std/num/float64

// ----------------------------------------------------------------------------
// Values
// ----------------------------------------------------------------------------

// A value in a database.
pub type sql-value
  SqlNull
  SqlInt( i : int )
  SqlFloat( f : float64 )
  SqlText( s : string )
  SqlBlob( b : bytes )

pub fun int/sql( i : int ) : sql-value
  SqlInt(i)

pub fun float64/sql( f : float64 ) : sql-value
  SqlFloat(f)

pub fun string/sql( s : string ) : sql-value
  SqlText(s)

pub fun bytes/sql( b : bytes ) : sql-value
  SqlBlob(b)

// Booleans are stored as 1 and 0.
pub fun bool/sql( b : bool ) : sql-value
  SqlInt(if b then 1 else 0)

// `Nothing` is stored as `NULL`.
pub fun maybe/sql( m : maybe<a>, ?sql : a -> sql-value ) : sql-value
  match m
    Just(x) -> x.sql
    Nothing -> SqlNull

pub fun sql-value/show( v : sql-value ) : string
  match v
    SqlNull -> "NULL"
    SqlInt(i) -> i.show
    SqlFloat(f) -> f.show
    SqlText(s) -> s.show
    SqlBlob(b) -> b.show

pub fun sql-value/(==)( a : sql-value, b : sql-value ) : bool
  match (a, b)
    (SqlNull, SqlNull) -> True
    (SqlInt(x), SqlInt(y)) -> x == y
    (SqlFloat(x), SqlFloat(y)) -> x == y
    (SqlText(x), SqlText(y)) -> x == y
    (SqlBlob(x), SqlBlob(y)) -> x.list == y.list
    _ -> False

// ----------------------------------------------------------------------------
// Rows
// ----------------------------------------------------------------------------

// A result row: the column names and their values.
pub struct row
  names : list<string>
  values : list<sql-value>

// The value of column `name` (`SqlNull` if there is no such column).
pub fun row/at( r : row, name : string ) : sql-value
  match zip(r.names, r.values).lookup(fn(n) n == name)
    Just(v) -> v
    Nothing -> SqlNull

// The value of the column at position `i` (from 0).
pub fun row/value( r : row, i : int ) : sql-value
  r.values.drop(i).head.default(SqlNull)

// The integer in column `name` (`Nothing` for NULL or a non-integer).
pub fun row/int( r : row, name : string ) : maybe<int>
  match r.at(name)
    SqlInt(i) -> Just(i)
    _ -> Nothing

// The number in column `name` (integers are converted).
pub fun row/float( r : row, name : string ) : maybe<float64>
  match r.at(name)
    SqlFloat(f) -> Just(f)
    SqlInt(i) -> Just(i.float64)
    _ -> Nothing

// The text in column `name`.
pub fun row/text( r : row, name : string ) : maybe<string>
  match r.at(name)
    SqlText(s) -> Just(s)
    _ -> Nothing

// The blob in column `name`.
pub fun row/blob( r : row, name : string ) : maybe<bytes>
  match r.at(name)
    SqlBlob(b) -> Just(b)
    _ -> Nothing

// Is column `name` NULL (or missing)?
pub fun row/is-null( r : row, name : string ) : bool
  match r.at(name)
    SqlNull -> True
    _ -> False

pub fun row/show( r : row ) : string
  "{" ++ zip(r.names, r.values).map(fn((n, v)) n ++ ": " ++ v.show).join(", ") ++ "}"

// ----------------------------------------------------------------------------
// The database effect
// ----------------------------------------------------------------------------

// Access to a database, handled by a driver (such as `with-sqlite` of
// `std/db/sqlite`). The operations return an `:error` so that SQL errors
// are raised where the operation is used (and `try` and `sql-transaction`
// there see them); use the functions below (`sql-exec`, ...).
pub effect sql-db
  // Run a script of SQL statements without parameters.
  fun sql-exec-op( sql : string ) : error<()>
  // Run one statement with parameters; the number of rows it changed.
  fun sql-execute-op( sql : string, params : list<sql-value> ) : error<int>
  // Run a query with parameters; its rows.
  fun sql-query-op( sql : string, params : list<sql-value> ) : error<list<row>>
  // The id of the last inserted row, if the database has one.
  fun sql-last-insert-id() : maybe<int>
  // The name of the driver (like `"sqlite"`).
  fun sql-driver() : string

// Run a script of SQL statements (without parameters).
pub fun sql-exec( sql : string ) : <sql-db,exn> ()
  sql-exec-op(sql).untry

// Run a statement with parameters; returns the number of rows it changed.
pub fun sql-execute( sql : string, params : list<sql-value> = [] ) : <sql-db,exn> int
  sql-execute-op(sql, params).untry

// Run a query with parameters; returns the result rows.
pub fun sql-query( sql : string, params : list<sql-value> = [] ) : <sql-db,exn> list<row>
  sql-query-op(sql, params).untry

// The first row of a query, if any.
pub fun sql-query-one( sql : string, params : list<sql-value> = [] ) : <sql-db,exn> maybe<row>
  sql-query(sql, params).head

// The first column of the first row of a query, if any.
pub fun sql-query-value( sql : string, params : list<sql-value> = [] ) : <sql-db,exn> maybe<sql-value>
  sql-query-one(sql, params).map(fn(r) r.value(0))

// Run `action` in a transaction (`BEGIN` ... `COMMIT`): it is rolled back
// if `action` raises an exception, which is raised again (also when rolling
// back fails).
pub fun sql-transaction( action : () -> <sql-db,exn|e> a ) : <sql-db,exn|e> a
  sql-exec("begin")
  val x = rollback-on-exn(action)
  sql-exec("commit")
  x

fun rollback-on-exn( action : () -> <sql-db,exn|e> a ) : <sql-db,exn|e> a
  with override final ctl throw-exn(exn)
    val _ = sql-exec-op("rollback")
    throw-exn(exn)
  action()

// For drivers: handle `sql-db` with the given operations, which may raise
// exceptions (they are passed to where the operation was used).
pub fun handle-sql-db( driver : string,
                       exec : string -> <exn|e> (),
                       execute : (string, list<sql-value>) -> <exn|e> int,
                       query : (string, list<sql-value>) -> <exn|e> list<row>,
                       last-insert-id : () -> e maybe<int>,
                       action : () -> <sql-db|e> a ) : e a
  with handler
    fun sql-exec-op(sql) try({ exec(sql) })
    fun sql-execute-op(sql, params) try({ execute(sql, params) })
    fun sql-query-op(sql, params) try({ query(sql, params) })
    fun sql-last-insert-id() last-insert-id()
    fun sql-driver() driver
  action()
