require 'test_helper'

class ResponseTest < BaseEngineTest

  def test_creation
    o = WebSvr::Response.new
    assert o
    assert_equal WebSvr::ResponseCode::SUCCESS, o.code
    assert_equal WebSvr::Response::HTML_TYPE, o.type
    refute o.data
  end

  def test_adding_content
    o = WebSvr::Response.new
    assert o
    assert_equal WebSvr::ResponseCode::SUCCESS, o.code
    assert_equal WebSvr::Response::HTML_TYPE, o.type
    refute o.data

    o.add 'one '
    o.add 'two '
    o.add 'three'

    assert_equal 'one two three', o.data
  end

  #
  # Adding content builds the payload without deprecation warnings (on
  # Ruby 4, adding to a string literal warns that it will be frozen).
  #
  def test_adding_content_without_warnings
    o = WebSvr::Response.new
    assert_no_deprecation_warnings { o.add 'one '; o.add 'two' }
    assert_equal 'one two', o.data
  end

  def test_the_header_hash
    o = WebSvr::Response.new

    headers = o.headers
    assert headers
    assert_equal 1, headers.count
    assert_equal "text/html", headers[ "Content-Type" ]
  end

  def test_the_result_array
    o = WebSvr::Response.new
    assert o
    assert_equal WebSvr::ResponseCode::SUCCESS, o.code
    assert_equal WebSvr::Response::HTML_TYPE, o.type
    o.add 'one two three'

    assert_equal 'one two three', o.data
    result = o.result
    assert result
    assert_equal 3, result.count
    assert_equal 200, result[0]
    assert_equal 'one two three', result[2]

    headers = result[1]
    assert headers
    assert_equal 1, headers.count
    assert_equal "text/html", headers[ "Content-Type" ]
  end
end
