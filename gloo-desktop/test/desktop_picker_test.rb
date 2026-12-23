# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# The [picker]: what its box shows, its list, picking one and several,
# and its messages, on the fake backend. The list itself is tested in
# desktop_pick_list_test, and what it shares with [field] there.
#
class DesktopPickerTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    log [string] :
    d [desktop] :
    data [can] :
      names [array] :
        Ann
        Bob
        King, Jr.
      authors [array] :
        Bob
      genre [string] : f
      genres [can] :
        Fiction : f
        Short_stories : s
    w [window] :
      content [panel] :
        layout [string] : form
        elements [can] :
          book [picker] :
            value [string] : Ann
            options [alias] : data.names
            on_change [script] :
              put log + 'book ' into log
          author [picker] :
            multiple [bool] : true
            value [array] :
              King, Jr.
              Ann
            options [alias] : data.names
            on_change [script] :
              put log + 'author ' into log
          linked [picker] :
            multiple [bool] : true
            value [alias] : data.authors
            options [alias] : data.names
          genre [picker] :
            value [alias] : data.genre
            options [alias] : data.genres
          bare [picker] :
            multiple [bool] : true
            options [alias] : data.names
          other [field] :
            value [decimal] : 1
  GLOO

  #
  # Start the app and open the window.
  #
  def open_app( source = APP )
    start_app source
    run_cmd 'tell w to open'
  end

  #
  # A control in the window, by name.
  #
  def control( name )
    return obj( "w.content.elements.#{name}" )
  end

  #
  # Send a control a message.
  #
  def tell( name, msg )
    run_cmd "tell w.content.elements.#{name} to #{msg}"
  end

  #
  # The text in the control's box.
  #
  def text( name )
    return control( name ).view.settings[ :text ]
  end

  #
  # The items of an array, as text.
  #
  def items( path )
    return obj( path ).children.map { |o| o.value.to_s }
  end

  def test_the_typename
    assert_equal 'picker', DesktopPicker.typename
    assert_equal 'picker', DesktopPicker.short_typename
  end

  def test_messages
    %w[pick open focus enable disable hide show].each do |msg|
      assert_includes DesktopPicker.messages, msg
    end
  end

  def test_doc_data
    assert_equal 'picker', DesktopPicker.doc_data[ :name ]
  end

  def test_created_with_a_value_and_options
    run_cmd 'create p as picker'
    assert_equal '', obj( 'p' ).find_child_value( 'value' )
    assert obj( 'p' ).find_child( 'options' )
  end


  # ---------------------------------------------------------------------
  #    The box
  # ---------------------------------------------------------------------

  def test_shows_what_is_picked
    warnings = capture_warnings { open_app }
    assert_empty warnings
    assert_equal 'Ann', text( 'book' )
    assert_equal 'King, Jr., Ann', text( 'author' )
    assert_equal 'Bob', text( 'linked' )
    assert_equal 'Fiction', text( 'genre' )
    assert_equal '', text( 'bare' )
  end

  def test_a_separator_in_quotes_keeps_its_spaces
    open_app APP.sub( "      author [picker] :\n", "      author [picker] :\n        separator [string] : ' - '\n" )
    assert_equal 'King, Jr. - Ann', text( 'author' )
  end

  def test_a_separator_without_quotes_is_used_as_it_is
    open_app APP.sub( "      author [picker] :\n", "      author [picker] :\n        separator [string] : /\n" )
    assert_equal 'King, Jr./Ann', text( 'author' )
    run_cmd "put ' + ' into w.content.elements.author.separator"
    assert_equal 'King, Jr. + Ann', text( 'author' )
  end

  def test_one_per_line
    open_app APP.sub( "      author [picker] :\n", "      author [picker] :\n        one_per_line [bool] : true\n" )
    assert_equal "King, Jr.\nAnn", text( 'author' )
    assert control( 'author' ).view.settings[ :one_per_line ]
    tall = obj( 'w.content' ).view.row_labels.map { |l| l.settings[ :tall ] }
    assert_equal [ false, true, false ], tall.first( 3 )
  end

  def test_a_put_shows_without_on_change
    open_app
    run_cmd "put 'Bob' into w.content.elements.book.value"
    assert_equal 'Bob', text( 'book' )
    run_cmd "put 'Bob' into w.content.elements.author.value.0"
    assert_equal 'Bob, Ann', text( 'author' )
    run_cmd "tell data.authors to add 'Ann'"
    assert_equal 'Bob, Ann', text( 'linked' )
    assert_equal '', obj( 'log' ).value
  end


  # ---------------------------------------------------------------------
  #    A value that doesn't fit
  # ---------------------------------------------------------------------

  def test_a_value_not_in_the_options_warns_and_is_shown
    warnings = capture_warnings { open_app APP.sub( 'value [string] : Ann', 'value [string] : Zoe' ) }
    assert_equal 1, warnings.size
    assert_match( /book: 'Zoe' is not one of its options/, warnings.first )
    assert_equal 'Zoe', text( 'book' )
  end

  def test_multiple_without_an_array_warns_and_picks_one
    source = APP.sub( "      book [picker] :\n", "      book [picker] :\n        multiple [bool] : true\n" )
    warnings = capture_warnings { open_app source }
    assert_match( /book: multiple needs an array/, warnings.join )
    tell 'book', 'open'
    refute control( 'book' ).view.list.several?
  end

  def test_an_array_without_multiple_warns_and_picks_several
    source = APP.sub( "author [picker] :\n        multiple [bool] : true\n", "author [picker] :\n" )
    warnings = capture_warnings { open_app source }
    assert_match( /author: its value is an array/, warnings.join )
    tell 'author', 'open'
    assert control( 'author' ).view.list.several?
  end


  # ---------------------------------------------------------------------
  #    The list
  # ---------------------------------------------------------------------

  def test_picking_one
    open_app
    view = control( 'book' ).view
    view.click
    assert view.list_open?
    assert_equal 'Choose Book', view.list_settings[ :title ]
    view.search 'king'
    view.press_enter
    refute view.list_open?
    assert_equal 'King, Jr.', control( 'book' ).find_child_value( 'value' )
    assert_equal 'King, Jr.', text( 'book' )
    assert_equal 'book', obj( 'log' ).value.strip
  end

  def test_picking_several
    open_app
    view = control( 'author' ).view
    view.click
    view.search 'bob'
    view.press_enter
    assert_equal [ 'King, Jr.', 'Ann' ], items( 'w.content.elements.author.value' )
    view.click_ok
    assert_equal [ 'King, Jr.', 'Ann', 'Bob' ], items( 'w.content.elements.author.value' )
    assert_equal 'King, Jr., Ann, Bob', text( 'author' )
    assert_equal 'author', obj( 'log' ).value.strip
  end

  def test_cancel_changes_nothing
    open_app
    view = control( 'author' ).view
    view.click
    view.press_enter
    view.click_cancel
    refute view.list_open?
    assert_equal [ 'King, Jr.', 'Ann' ], items( 'w.content.elements.author.value' )
    assert_equal '', obj( 'log' ).value
  end

  def test_the_same_pick_is_no_change
    open_app
    view = control( 'author' ).view
    view.click
    view.click_ok
    assert_equal '', obj( 'log' ).value
  end

  def test_clear_picks_nothing
    open_app
    control( 'book' ).view.click
    control( 'book' ).view.click_clear
    assert_equal '', control( 'book' ).find_child_value( 'value' )
    assert_equal '', text( 'book' )
  end

  def test_picks_go_through_an_alias_and_are_followed
    open_app
    view = control( 'linked' ).view
    view.click
    view.search 'ann'
    view.press_enter
    view.click_ok
    assert_equal %w[Bob Ann], items( 'data.authors' )
    tell 'genre', "pick 's'"
    assert_equal 's', obj( 'data.genre' ).value
    assert_equal 'Short stories', text( 'genre' )
  end

  def test_an_array_is_made_when_there_is_no_value
    open_app
    tell 'bare', "pick 'Ann' 'Bob'"
    assert_equal %w[Ann Bob], items( 'w.content.elements.bare.value' )
    assert_equal 'Ann, Bob', text( 'bare' )
  end

  def test_a_sheet_unless_window_is_true
    open_app APP.sub( "      book [picker] :\n", "      book [picker] :\n        window [bool] : true\n" )
    tell 'book', 'open'
    assert control( 'book' ).view.list_settings[ :window ]
    tell 'author', 'open'
    refute control( 'author' ).view.list_settings[ :window ]
  end

  def test_opening_another_cancels_the_first
    open_app
    tell 'book', 'open'
    tell 'author', 'open'
    refute control( 'book' ).view.list_open?
    assert control( 'author' ).view.list_open?
  end

  def test_opening_finishes_what_was_typed
    open_app
    control( 'other' ).view.type( 'abc' )
    warnings = capture_warnings { tell 'book', 'open' }
    assert_equal 1, warnings.size
  end

  def test_closing_the_window_cancels_the_list
    open_app
    view = control( 'book' ).view
    view.click
    run_cmd 'tell w to close'
    refute view.list_open?
    assert_equal 'Ann', control( 'book' ).find_child_value( 'value' )
  end


  # ---------------------------------------------------------------------
  #    pick and open
  # ---------------------------------------------------------------------

  def test_pick_replaces_what_was_picked
    open_app
    tell 'author', "pick 'Bob' 'Ann'"
    assert_equal %w[Bob Ann], items( 'w.content.elements.author.value' )
    assert_equal 'author', obj( 'log' ).value.strip
    tell 'author', "pick ''"
    assert_equal [], items( 'w.content.elements.author.value' )
  end

  def test_pick_what_is_not_an_option_is_an_error
    open_app
    tell 'author', "pick 'Bob' 'Zoe'"
    assert_match( /Could not pick 'Zoe' in .*author: it is not one of its options/, @engine.heap.error.value )
    assert_equal false, @engine.heap.it.value
    assert_equal [ 'King, Jr.', 'Ann' ], items( 'w.content.elements.author.value' )
  end

  def test_pick_two_when_only_one_can_be_is_an_error
    open_app
    tell 'book', "pick 'Bob' 'Ann'"
    assert_match( /Could not pick 2 in .*book: only one can be picked/, @engine.heap.error.value )
    assert_equal 'Ann', control( 'book' ).find_child_value( 'value' )
  end

  def test_open_when_a_person_could_not_is_an_error
    open_app
    tell 'book', 'disable'
    tell 'book', 'open'
    assert_match( /Could not open .*book: it is disabled/, @engine.heap.error.value )
  end

  def test_an_alias_to_nothing_is_an_error
    capture_warnings { open_app APP.sub( 'value [alias] : data.genre', 'value [alias] : data.nope' ) }
    tell 'genre', "pick 's'"
    assert_match( /Could not set the value of .*genre: Object 'data.nope' was not found/, @engine.heap.error.value )
  end

end
