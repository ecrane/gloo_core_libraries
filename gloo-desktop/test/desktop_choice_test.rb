# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# The [choice]: its options, its value both ways, a value that isn't an
# option, and pick, on the fake backend. What it shares with [field] is
# tested there.
#
class DesktopChoiceTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    log [string] :
    d [desktop] :
    data [can] :
      color [string] : r
      colors [can] :
        Red : r
        Blue : b
      sizes [array] :
        small
        large
    w [window] :
      content [panel] :
        elements [can] :
          medium [choice] :
            value [string] : iBook
            options [can] :
              Book : Book
              iBook : iBook
              Audio_book : audio
            on_change [script] :
              put log + 'change ' into log
          color [choice] :
            value [alias] : data.color
            options [alias] : data.colors
          size [choice] :
            value [string] :
            options [alias] : data.sizes
          rating [choice] :
            value [int] : 2
            options [can] :
              Good : 1
              Better : 2
          bare [choice] :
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
  # One of the settings the control's view has.
  #
  def view_setting( name, setting )
    return control( name ).view.settings[ setting ]
  end

  def test_the_typename
    assert_equal 'choice', DesktopChoice.typename
    assert_equal 'choice', DesktopChoice.short_typename
  end

  def test_messages
    %w[pick focus enable disable hide show].each do |msg|
      assert_includes DesktopChoice.messages, msg
    end
  end

  def test_doc_data
    assert_equal 'choice', DesktopChoice.doc_data[ :name ]
  end

  def test_created_with_a_value_and_options
    run_cmd 'create c as choice'
    assert_equal '', obj( 'c' ).find_child_value( 'value' )
    assert obj( 'c' ).find_child( 'options' )
  end


  # ---------------------------------------------------------------------
  #    Options and value to the drop-down
  # ---------------------------------------------------------------------

  def test_shows_names_and_the_one_picked
    warnings = capture_warnings { open_app }
    assert_empty warnings
    assert_equal :choice, control( 'medium' ).view.kind
    assert_equal [ 'Book', 'iBook', 'Audio book' ], view_setting( 'medium', :options )
    assert_equal 1, view_setting( 'medium', :picked )
  end

  def test_options_through_an_alias
    open_app
    assert_equal %w[Red Blue], view_setting( 'color', :options )
    assert_equal 0, view_setting( 'color', :picked )
  end

  def test_an_array_shows_its_items
    open_app
    assert_equal %w[small large], view_setting( 'size', :options )
    tell 'size', "pick 'large'"
    assert_equal 'large', control( 'size' ).find_child_value( 'value' )
  end

  def test_adding_to_the_array_shows
    open_app
    run_cmd "tell data.sizes to add 'huge'"
    assert_equal %w[small large huge], view_setting( 'size', :options )
  end

  def test_a_missing_list_is_empty
    open_app
    assert_equal [], view_setting( 'bare', :options )
    assert_nil view_setting( 'bare', :picked )
  end

  def test_a_put_shows_without_on_change
    open_app
    run_cmd "put 'audio' into w.content.elements.medium.value"
    assert_equal 2, view_setting( 'medium', :picked )
    assert_equal '', obj( 'log' ).value
  end


  # ---------------------------------------------------------------------
  #    A value that isn't an option
  # ---------------------------------------------------------------------

  def test_a_value_not_in_the_options_warns_and_is_left_alone
    warnings = capture_warnings { open_app APP.sub( 'value [string] : iBook', 'value [string] : Vinyl' ) }
    assert_equal 1, warnings.size
    assert_match( /medium: 'Vinyl' is not one of its options, so nothing is shown as picked/, warnings.first )
    assert_nil view_setting( 'medium', :picked )
    assert_equal 'Vinyl', control( 'medium' ).find_child_value( 'value' )
  end

  def test_a_put_of_a_value_not_in_the_options_warns_once
    open_app
    warnings = capture_warnings do
      run_cmd "put 'Vinyl' into w.content.elements.medium.value"
      tell 'medium', 'disable'
    end
    assert_equal 1, warnings.size
    assert_nil view_setting( 'medium', :picked )
  end

  def test_a_blank_value_shows_nothing_without_a_warning
    warnings = capture_warnings { open_app APP.sub( 'value [string] : iBook', 'value [string] :' ) }
    assert_empty warnings
    assert_nil view_setting( 'medium', :picked )
  end

  def test_a_blank_option_shows_for_a_blank_value
    source = APP.sub( 'value [string] : iBook', 'value [string] :' ).sub( 'Audio_book : audio', 'None :' )
    open_app source
    assert_equal 2, view_setting( 'medium', :picked )
  end


  # ---------------------------------------------------------------------
  #    Picking
  # ---------------------------------------------------------------------

  def test_picking_sets_the_value
    open_app
    tell 'medium', "pick 'audio'"
    assert_equal 'audio', control( 'medium' ).find_child_value( 'value' )
    assert_equal 2, view_setting( 'medium', :picked )
    assert_equal 0, control( 'medium' ).view.updates
    assert_equal 'change', obj( 'log' ).value.strip
  end

  def test_picking_the_same_one_changes_nothing
    open_app
    tell 'medium', "pick 'iBook'"
    assert_equal '', obj( 'log' ).value
  end

  def test_picking_writes_through_an_alias
    open_app
    tell 'color', "pick 'b'"
    assert_equal 'b', obj( 'data.color' ).value
  end

  def test_picking_converts_by_the_values_type
    open_app
    tell 'rating', 'pick 1'
    assert_equal 1, control( 'rating' ).find_child_value( 'value' )
    assert_equal 0, view_setting( 'rating', :picked )
  end

  def test_picking_what_is_not_an_option_is_an_error
    open_app
    tell 'medium', "pick 'Vinyl'"
    assert_match( /Could not pick 'Vinyl' in .*medium: it is not one of its options/, @engine.heap.error.value )
    assert_equal false, @engine.heap.it.value
    assert_equal 'iBook', control( 'medium' ).find_child_value( 'value' )
  end

  def test_picking_when_a_person_could_not_is_an_error
    start_app
    tell 'medium', "pick 'Book'"
    assert_match( /Could not pick in .*medium: its window isn't open/, @engine.heap.error.value )
  end

end
