# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'

#
# The list a [picker] opens: searching, the highlight, and picking one
# or several, with no window.
#
class DesktopPickListTest < Minitest::Test

  OPTIONS = [ %w[Ann a], %w[Bob b], %w[Joanna j], [ 'King, Jr.', 'k' ] ].freeze

  #
  # A list with these picked.
  #
  def list( picked = [], several: false )
    return DesktopPickList.new( OPTIONS, picked, several )
  end

  def test_shows_all_and_highlights_the_first
    assert_equal [ [ 'Ann' ], [ 'Bob' ], [ 'Joanna' ], [ 'King, Jr.' ] ], list.rows
    assert_equal 0, list.highlight
  end

  def test_highlights_the_one_picked
    assert_equal 2, list( [ 'j' ] ).highlight
  end

  def test_search_is_anywhere_ignoring_case
    l = list
    l.search( ' ANN ' )
    assert_equal [ [ 'Ann' ], [ 'Joanna' ] ], l.rows
  end

  def test_the_highlight_stays_within_the_rows
    l = list
    l.move( -1 )
    assert_equal 0, l.highlight
    l.move( 10 )
    assert_equal 3, l.highlight
    l.search( 'ann' )
    assert_equal 0, l.highlight
  end

  def test_no_rows_has_nothing_to_pick
    l = list( [ 'a' ] )
    l.search( 'zzz' )
    l.move( 1 )
    assert_nil l.highlight
    refute l.choose
    assert_nil l.finished
  end

  def test_choosing_one_finishes
    l = list( [ 'a' ] )
    l.move( 1 )
    assert l.choose
    assert_equal [ 'b' ], l.finished
  end

  def test_clearing_one_finishes_and_several_does_not
    assert list( [ 'a' ] ).clear
    l = list( %w[a b], several: true )
    refute l.clear
    assert_equal [], l.finished
  end

  def test_several_ticks_and_unticks_in_the_order_picked
    l = list( [ 'k' ], several: true )
    l.search( 'bob' )
    refute l.choose
    l.search( 'ann' )
    l.choose
    assert_equal %w[k b a], l.finished
    l.choose
    assert_equal %w[k b], l.finished
  end

  def test_those_picked_come_first_and_rows_stay_put
    l = list( %w[k b], several: true )
    assert_equal [ [ '✓', 'King, Jr.' ], [ '✓', 'Bob' ], [ '', 'Ann' ], [ '', 'Joanna' ] ], l.rows
    l.choose
    assert_equal [ '', 'King, Jr.' ], l.rows.first
  end

  def test_a_value_that_is_not_an_option_is_at_the_top
    assert_equal [ 'Zoe' ], list( [ 'Zoe' ] ).rows.first
    assert_equal [ 'Zoe' ], list( [ 'Zoe' ] ).finished
    l = list( %w[Zoe a], several: true )
    assert_equal [ '✓', 'Zoe' ], l.rows.first
    l.choose
    assert_equal [ 'a' ], l.finished
  end

end
