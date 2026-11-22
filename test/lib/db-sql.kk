// Code written against the driver-independent `sql-db` effect, run with SQLite.
import std/db/sql
import std/db/sqlite
import std/num/float64

fun setup() : <sql-db,exn> ()
  sql-exec("create table item(id integer primary key, name text not null, price real, note text)")

fun add( name : string, price : float64 ) : <sql-db,exn> int
  val n = sql-execute("insert into item(name, price, note) values (?, ?, ?)", [name.sql, price.sql, SqlNull])
  sql-last-insert-id().default(0 - n)

fun total() : <sql-db,exn> float64
  match sql-query-value("select sum(price) from item")
    Just(SqlFloat(f)) -> f
    Just(SqlInt(i)) -> i.float64
    _ -> 0.0

fun main()
  with with-sqlite(":memory:")
  println(sql-driver())
  setup()
  println(add("apple", 0.5))
  println(add("pear", 0.75))
  println(total())
  // a transaction that fails is rolled back
  println(catch(fn(e) "rolled back: " ++ e.message, {
    sql-transaction
      val _ = add("melon", 3.0)
      throw("out of stock")
    "committed"
  }))
  println(total())
  // a SQL error inside a transaction is caught where it happens
  println(catch(fn(e) e.message.contains("NOT NULL").show, {
    sql-transaction
      println("adding without a name")
      sql-execute("insert into item(name) values (?)", [SqlNull])
    "inserted"
  }))
  // one that succeeds is kept
  val n = sql-transaction
    add("plum", 1.25)
  println((n, total()))
  sql-query("select id, name, price, note from item order by id").foreach(fn(r) println(r.show))
  println(sql-query-one("select name from item where price > ?", [1.0.sql]).map(fn(r) r.text("name")))
  println(catch(fn(e) e.message.contains("no such table").show, { sql-query("select * from missing").length.show }))
  // the database-specific API still works
  with-database(":memory:") fn(db)
    db.exec("create table t(x int)")
    db.handle-sql
      val _ = sql-execute("insert into t values (?)", [42.sql])
      ()
    println(db.query-value("select x from t"))
