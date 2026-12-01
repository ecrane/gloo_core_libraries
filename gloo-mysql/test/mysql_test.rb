require 'test_helper'
require 'minitest/mock'

#
# Minimal stand-ins for the mysql2 gem's Client/PreparedStatement/
# result-set objects. Mysql#get_client hardcodes `Mysql2::Client.new`
# (no injection seam), so tests here stub that class method directly
# via Minitest's Object#stub - never a real TCP connection, but the
# real error-handling and result-shaping code in query/connects? runs
# for real. There IS a live MySQL server reachable on localhost:3306
# on this machine; deliberately never connected to from any test -
# unknown credentials, unknown blast radius, same rule as gloo-web's
# network caution.
#
class FakeMysql2ResultSet
  attr_reader :fields

  def initialize( fields, rows )
    @fields = fields
    @rows = rows
  end

  def each( &block )
    @rows.each( &block )
  end
end

class FakeMysql2PreparedStatement
  def initialize( result_set )
    @result_set = result_set
  end

  def execute( *_params, **_opts )
    return @result_set
  end
end

class FakeMysql2Client

  attr_reader :closed

  #
  # Set up with the result to return, or an error to raise on query.
  #
  def initialize( fields, rows, error = nil )
    @result_set = FakeMysql2ResultSet.new( fields, rows )
    @error = error
    @closed = false
  end

  #
  # The connection is alive.
  #
  def ping
    return true
  end

  #
  # Run a query: return the result, or raise the error.
  #
  def query( _sql, **_opts )
    raise @error if @error

    return @result_set
  end

  #
  # Close the connection.
  #
  def close
    @closed = true
  end

  def prepare( _sql )
    return FakeMysql2PreparedStatement.new( @result_set )
  end

end

class MysqlTest < BaseEngineTest

  def test_the_typename
    assert_equal 'mysql', Mysql.typename
  end

  def test_the_short_typename
    assert_equal 'mysql', Mysql.short_typename
  end

  def test_doc_data
    data = Mysql.doc_data
    assert_equal Mysql.typename, data[ :name ]
    assert_equal Mysql.short_typename, data[ :shortcut ]
  end

  def test_find_type
    assert @dic.find_obj( 'mysql' )
    assert @dic.find_obj( 'MySQL' )
    assert @dic.find_obj( 'Mysql' )
  end

  def test_messages
    msgs = Mysql.messages
    assert msgs
    assert msgs.include?( 'verify' )
    assert msgs.include?( 'unload' )
  end

  def test_adds_children_on_create
    o = Mysql.new( @engine )
    assert o.add_children_on_create?
  end

  def test_that_children_are_added_on_create
    i = @engine.parser.parse_immediate 'create o as mysql'
    i.run
    assert_equal 1, @engine.heap.root.child_count
    obj = @engine.heap.root.children.first
    assert obj
    assert_equal 'o', obj.name
    assert_equal 4, obj.child_count
    assert_equal 'host', obj.children.first.name
    assert_equal 'database', obj.children[ 1 ].name
    assert_equal 'username', obj.children[ 2 ].name
    assert_equal 'password', obj.children.last.name
  end

  def create_mysql
    i = @engine.parser.parse_immediate 'create o as mysql'
    i.run
    return @engine.heap.root.find_child( 'o' )
  end

  #
  # The original version of this test put 'localhost' as the host
  # and called the real 'verify' message expecting it to fail (no
  # username/database/password set). That happened to pass, but only
  # because it was actually reaching the real MySQL server on this
  # machine and getting an auth rejection - a real, if incidental,
  # network dependency this suite shouldn't have. Stubbing
  # Mysql2::Client.new exercises the exact same error-handling code
  # path deterministically, without ever touching the network.
  #
  def test_verify_returns_false_and_records_the_error_on_a_connection_failure
    o = create_mysql
    Mysql2::Client.stub( :new, ->( *_args ) { raise Mysql2::Error, 'simulated connection failure' } ) do
      o.msg_verify
    end

    assert_equal false, @engine.heap.it.value
    assert_equal "Could not connect to mysql 'o': simulated connection failure", @engine.heap.error.value
  end

  def test_verify_returns_true_when_the_client_connects
    o = create_mysql
    Mysql2::Client.stub( :new, ->( *_args ) { FakeMysql2Client.new( [], [] ) } ) do
      o.msg_verify
    end

    assert_equal true, @engine.heap.it.value
  end

  def test_query_without_params_returns_heads_and_rows
    o = create_mysql
    fake_client = FakeMysql2Client.new( [ 'id', 'name' ], [ [ 1, 'Ann' ], [ 2, 'Bo' ] ] )

    heads, rows = Mysql2::Client.stub( :new, ->( *_args ) { fake_client } ) do
      o.query( 'SELECT id, name FROM t' )
    end

    assert_equal [ 'id', 'name' ], heads
    assert_equal [ [ 1, 'Ann' ], [ 2, 'Bo' ] ], rows
  end

  def test_query_with_params_returns_heads_and_rows
    o = create_mysql
    fake_client = FakeMysql2Client.new( [ 'name' ], [ [ 'Ann' ] ] )

    heads, rows = Mysql2::Client.stub( :new, ->( *_args ) { fake_client } ) do
      o.query( 'SELECT name FROM t WHERE id = ?', [ 1 ] )
    end

    assert_equal [ 'name' ], heads
    assert_equal [ [ 'Ann' ] ], rows
  end

  #
  # A connection failure comes out of query as an exception, for
  # gloo-db's Query to report (the shared driver rule).
  #
  def test_query_raises_when_the_connection_itself_fails
    o = create_mysql

    assert_raises( StandardError ) do
      Mysql2::Client.stub( :new, ->( *_args ) { raise StandardError, 'boom' } ) do
        o.query( 'SELECT 1' )
      end
    end
  end

  def test_get_query_result_builds_a_query_result_from_the_query_shape
    o = create_mysql
    result = o.get_query_result( [ [ 'id' ], [ [ 1 ], [ 2 ] ] ] )

    assert_kind_of QueryResult, result
    assert result.has_data_to_show?
  end

  #
  # verify closes the connection it opened.
  #
  def test_verify_closes_the_connection
    o = create_mysql
    client = FakeMysql2Client.new( [], [] )
    Mysql2::Client.stub( :new, ->( *_args ) { client } ) { o.msg_verify }
    assert client.closed
  end

  #
  # A database error comes out of query, rather than an empty result.
  #
  def test_query_with_a_database_error_raises_it
    o = create_mysql
    client = FakeMysql2Client.new( [], [], Mysql2::Error.new( 'no such table' ) )
    Mysql2::Client.stub( :new, ->( *_args ) { client } ) do
      assert_raises( Mysql2::Error ) { o.query( 'SELECT * FROM nope' ) }
    end
  end

  #
  # Mysql2 errors are the driver's database errors.
  #
  def test_database_errors
    assert_equal [ Mysql2::Error ], create_mysql.database_errors
  end

  #
  # Set up a query object (q) on the mysql connection (o).
  #
  def build_query( sql )
    create_mysql
    @engine.parser.run 'create q as query'
    @engine.parser.run "put 'o' into q.database*"
    @engine.parser.run "put '#{sql}' into q.sql"
  end

  #
  # Through gloo-db's query: a database error is one readable error,
  # and it is false.
  #
  def test_query_run_with_a_database_error_is_a_readable_error
    build_query( 'SELECT * FROM nope' )
    client = FakeMysql2Client.new( [], [], Mysql2::Error.new( "Table 'x.nope' doesn't exist" ) )
    Mysql2::Client.stub( :new, ->( *_args ) { client } ) { @engine.parser.run 'tell q to run' }

    assert_equal "Query failed: Table 'x.nope' doesn't exist", @engine.heap.error.value
    assert_equal false, @engine.heap.it.value
  end

  #
  # Through gloo-db's query: a query that runs puts true in it.
  #
  def test_query_run_puts_true_in_it
    build_query( 'SELECT id FROM t' )
    client = FakeMysql2Client.new( [ 'id' ], [ [ 1 ] ] )
    Mysql2::Client.stub( :new, ->( *_args ) { client } ) { @engine.parser.run 'tell q to run' }

    assert_equal true, @engine.heap.it.value
    refute @engine.error?
  end

end
