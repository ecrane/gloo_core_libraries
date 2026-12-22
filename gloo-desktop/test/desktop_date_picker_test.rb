# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# The [date_picker]: its value both ways, no date, a value that isn't a
# date, and pick, on the fake backend. What it shares with [field] is
# tested there.
#
class DesktopDatePickerTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    log [string] :
    d [desktop] :
    data [can] :
      due [date] : 2026.05.01
    w [window] :
      content [panel] :
        elements [can] :
          read [date_picker] :
            value [date] : 2026.03.14
            on_change [script] :
              put log + 'change ' into log
          unread [date_picker] :
            value [date] :
          due [date_picker] :
            value [alias] : data.due
            allow_blank [bool] : false
          text [date_picker] :
            value [string] : 2026-02-03
          bare [date_picker] :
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
  # The date the control shows, or nil.
  #
  def shown( name )
    return control( name ).view.settings[ :date ]
  end

  #
  # A control's value.
  #
  def value( name )
    return control( name ).find_child_value( 'value' )
  end

  def test_the_typename
    assert_equal 'date_picker', DesktopDatePicker.typename
    assert_equal 'datep', DesktopDatePicker.short_typename
  end

  def test_messages
    %w[pick focus enable disable hide show].each do |msg|
      assert_includes DesktopDatePicker.messages, msg
    end
  end

  def test_doc_data
    assert_equal 'date_picker', DesktopDatePicker.doc_data[ :name ]
  end

  def test_created_with_a_blank_date
    warnings = capture_warnings { run_cmd 'create p as date_picker' }
    assert_empty warnings
    assert_equal 'date', obj( 'p' ).find_child( 'value' ).type_display
    assert_equal '', obj( 'p' ).find_child_value( 'value' ).to_s
  end

  def test_shows_its_value
    warnings = capture_warnings { open_app }
    assert_empty warnings
    assert_equal :date_picker, control( 'read' ).view.kind
    assert_equal Date.new( 2026, 3, 14 ), shown( 'read' )
    assert_equal Date.new( 2026, 5, 1 ), shown( 'due' )
    assert_equal Date.new( 2026, 2, 3 ), shown( 'text' )
    assert_nil shown( 'unread' )
    assert_nil shown( 'bare' )
  end

  def test_allow_blank_is_true_unless_false
    open_app
    assert control( 'read' ).view.settings[ :allow_blank ]
    refute control( 'due' ).view.settings[ :allow_blank ]
  end

  def test_a_put_shows_without_on_change
    open_app
    run_cmd "put '2026.04.01' into w.content.elements.read.value"
    assert_equal Date.new( 2026, 4, 1 ), shown( 'read' )
    run_cmd "put '' into w.content.elements.read.value"
    assert_nil shown( 'read' )
    assert_equal '', obj( 'log' ).value
  end

  def test_picking_sets_the_value
    open_app
    tell 'read', "pick '2026.12.25'"
    assert_equal '2026.12.25', value( 'read' )
    assert_equal 0, control( 'read' ).view.updates
    tell 'read', "pick '2026-12-25'"
    assert_equal 'change', obj( 'log' ).value.strip
  end

  def test_picking_no_date_blanks_the_value
    open_app
    tell 'read', "pick ''"
    assert_equal '', value( 'read' ).to_s
    assert_nil shown( 'read' )
    assert_equal 'change', obj( 'log' ).value.strip
  end

  def test_picking_a_first_date
    open_app
    tell 'unread', "pick 'today'"
    assert_equal Date.today.strftime( '%Y.%m.%d' ), value( 'unread' )
  end

  def test_picking_writes_through_an_alias
    open_app
    tell 'due', "pick '2026.06.01'"
    assert_equal '2026.06.01', obj( 'data.due' ).value
  end

  def test_picking_into_a_string_uses_gloos_date_text
    open_app
    tell 'text', "pick '2026-12-25'"
    assert_equal '2026.12.25', value( 'text' )
  end

  def test_picking_with_no_value_child_makes_a_date
    open_app
    tell 'bare', "pick '2026.12.25'"
    assert_equal '2026.12.25', value( 'bare' )
    assert_equal 'date', control( 'bare' ).find_child( 'value' ).type_display
  end

  def test_picking_what_is_not_a_date_is_an_error
    open_app
    tell 'read', "pick 'someday'"
    assert_match( /Could not pick 'someday' in .*read: it is not a date/, @engine.heap.error.value )
    assert_equal false, @engine.heap.it.value
    assert_equal Date.new( 2026, 3, 14 ), shown( 'read' )
  end

  def test_picking_no_date_when_it_must_have_one_is_an_error
    open_app
    tell 'due', "pick ''"
    assert_match( /Could not pick no date in .*due: allow_blank is false/, @engine.heap.error.value )
    assert_equal '2026.05.01', obj( 'data.due' ).value
  end

  def test_a_value_that_is_not_a_date_warns_and_is_left_alone
    warnings = capture_warnings { open_app APP.sub( '2026-02-03', 'someday' ) }
    assert_equal 1, warnings.size
    assert_match( /text: 'someday' is not a date, so no date is shown/, warnings.first )
    assert_nil shown( 'text' )
    assert_equal 'someday', value( 'text' )
  end

  def test_a_blank_value_that_must_have_a_date_is_set_to_today
    source = APP.sub( 'due [date] : 2026.05.01', 'due [date] :' )
                .sub( "allow_blank [bool] : false", "allow_blank [bool] : false\n        on_change [script] :\n          put 'changed' into log" )
    warnings = capture_warnings { open_app source }
    assert_empty warnings
    assert_equal today, obj( 'data.due' ).value
    assert_equal Date.today, shown( 'due' )
    assert_equal '', obj( 'log' ).value
  end

  def test_blanking_one_that_must_have_a_date_sets_today
    open_app
    run_cmd "put '' into data.due"
    assert_equal today, obj( 'data.due' ).value
    assert_equal Date.today, shown( 'due' )
  end

  def test_one_that_must_have_a_date_with_no_value_child_gets_one
    open_app APP.sub( 'bare [date_picker] :', "bare [date_picker] :\n        allow_blank [bool] : false" )
    assert_equal today, value( 'bare' )
  end

  def test_a_value_that_is_not_a_date_is_not_replaced_by_today
    source = APP.sub( 'due [date] : 2026.05.01', 'due [string] : someday' )
    warnings = capture_warnings { open_app source }
    assert_equal 1, warnings.size
    assert_equal 'someday', obj( 'data.due' ).value
  end

  #
  # Today, as gloo writes it.
  #
  def today
    return Date.today.strftime( '%Y.%m.%d' )
  end

end
