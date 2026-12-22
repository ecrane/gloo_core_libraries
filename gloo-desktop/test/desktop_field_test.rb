# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# The [field]: its value both ways, its events, Enter and the default
# button, and the messages that act as a person, on the fake backend.
#
class DesktopFieldTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    log [string] :
    d [desktop] :
    data [can] :
      name [string] : Ada
    w [window] :
      content [panel] :
        elements [can] :
          title [field] :
            value [string] : Emma
            on_change [script] :
              put log + 'change ' into log
            on_gain_focus [script] :
              put log + 'in ' into log
            on_lose_focus [script] :
              put log + 'out ' into log
          echo [label] :
            text [alias] : w.content.elements.title.value
          price [field] :
            value [decimal] : 2.5
          linked [field] :
            value [alias] : data.name
          linked_echo [label] :
            text [alias] : data.name
          search [field] :
            value [string] :
            on_submit [script] :
              put log + 'submit ' into log
          notes [field] :
            value [text] : one
            multiline [bool] : true
          bare [field] :
          save [button] :
            default [bool] : true
            on_click [script] :
              put log + 'save ' into log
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
  # The text a field shows.
  #
  def shown( name )
    return control( name ).view.settings[ :text ]
  end

  #
  # What the scripts logged.
  #
  def log
    return obj( 'log' ).value.strip
  end


  # ---------------------------------------------------------------------
  #    The type
  # ---------------------------------------------------------------------

  def test_the_typename
    assert_equal 'field', DesktopField.typename
    assert_equal 'field', DesktopField.short_typename
  end

  def test_messages
    %w[type press_enter focus enable disable hide show].each do |msg|
      assert_includes DesktopField.messages, msg
    end
  end

  def test_doc_data
    data = DesktopField.doc_data
    assert_equal 'field', data[ :name ]
    refute_empty data[ :examples ]
  end

  def test_created_with_a_value
    run_cmd 'create f as field'
    assert_equal '', obj( 'f' ).find_child_value( 'value' )
  end


  # ---------------------------------------------------------------------
  #    Value to field
  # ---------------------------------------------------------------------

  def test_shows_its_value
    open_app
    assert_equal :field, control( 'title' ).view.kind
    assert_equal 'Emma', shown( 'title' )
    assert_equal '2.5', shown( 'price' )
    assert_equal '', shown( 'bare' )
  end

  def test_a_put_shows_without_on_change
    open_app
    run_cmd "put 'Dune' into w.content.elements.title.value"
    assert_equal 'Dune', shown( 'title' )
    assert_empty log
  end

  def test_multiline_setting
    open_app
    assert control( 'notes' ).view.settings[ :multiline ]
    refute control( 'title' ).view.settings[ :multiline ]
  end


  # ---------------------------------------------------------------------
  #    Field to value
  # ---------------------------------------------------------------------

  def test_typing_sets_the_value
    open_app
    tell 'title', "type 'Dune'"
    assert_equal 'Dune', control( 'title' ).find_child_value( 'value' )
    assert_equal 'change', log
  end

  def test_typing_skips_only_its_own_echo
    open_app
    tell 'title', "type 'Dune'"
    assert_equal 0, control( 'title' ).view.updates
    assert_equal 'Dune', control( 'echo' ).view.settings[ :text ]
  end

  def test_typing_the_same_text_changes_nothing
    open_app
    tell 'title', "type 'Emma'"
    assert_empty log
  end

  def test_typing_is_converted_and_stays_as_typed
    open_app
    tell 'price', "type '1.'"
    assert_equal 1.0, control( 'price' ).find_child_value( 'value' )
    assert_equal '1.', shown( 'price' )
  end

  def test_another_setting_leaves_typing_as_typed
    open_app
    tell 'price', "type '1.'"
    tell 'price', 'disable'
    assert_equal '1.', shown( 'price' )
  end

  def test_a_put_replaces_typing
    open_app
    tell 'price', "type '1.'"
    run_cmd 'put 1 into w.content.elements.price.value'
    assert_equal '1.0', shown( 'price' )
  end

  def test_on_change_can_set_the_value
    source = APP.sub( "put log + 'change ' into log", "put 'EMMA' into w.content.elements.title.value" )
    open_app source
    tell 'title', "type 'emma'"
    assert_equal 'EMMA', shown( 'title' )
  end

  def test_typing_with_no_value_child_makes_one
    open_app
    tell 'bare', "type 'hi'"
    assert_equal 'hi', control( 'bare' ).find_child_value( 'value' )
    assert_equal 'hi', shown( 'bare' )
  end

  def test_reopening_shows_the_value
    open_app
    tell 'price', "type '1.'"
    run_cmd 'tell w to close'
    run_cmd 'tell w to open'
    assert_equal '1.0', shown( 'price' )
  end


  # ---------------------------------------------------------------------
  #    Finishing what was typed
  # ---------------------------------------------------------------------

  #
  # Type abc in the decimal field, with no warning yet; then do what
  # finishes it, and check for one warning and the value shown.
  #
  def check_finished_by
    open_app
    tell 'price', 'focus'
    warnings = capture_warnings { tell 'price', "type 'abc'" }
    assert_empty warnings
    assert_equal 'abc', shown( 'price' )
    view = control( 'price' ).view

    warnings = capture_warnings { yield }
    assert_equal 1, warnings.size
    assert_match( /'abc' is not a decimal number; using 0\.0/, warnings.first )
    assert_equal '0.0', view.settings[ :text ]
  end

  def test_leaving_the_field_finishes
    check_finished_by { tell 'title', 'focus' }
  end

  def test_enter_finishes
    check_finished_by { tell 'price', 'press_enter' }
    assert_equal 'save', log
  end

  def test_enter_with_on_submit_finishes
    open_app APP.sub( "search [field] :\n        value [string] :", "search [field] :\n        value [int] :" )
    tell 'search', "type 'abc'"
    warnings = capture_warnings { tell 'search', 'press_enter' }
    assert_equal 1, warnings.size
    assert_equal '0', shown( 'search' )
    assert_equal 'submit', log
  end

  def test_clicking_a_button_finishes
    check_finished_by { tell 'save', 'click' }
  end

  def test_closing_the_window_finishes
    check_finished_by { run_cmd 'tell w to close' }
  end

  def test_finishing_good_text_shows_the_value_without_a_warning
    open_app
    tell 'price', 'focus'
    tell 'price', "type '2.50'"
    warnings = capture_warnings { tell 'title', 'focus' }
    assert_empty warnings
    assert_equal '2.5', shown( 'price' )
  end

  def test_finishing_does_not_run_on_change
    source = APP.sub( 'value [string] : Emma', 'value [int] : 1' )
    open_app source
    tell 'title', "type 'abc'"
    capture_warnings { tell 'save', 'click' }
    assert_equal 'change save', log
  end

  def test_finishing_text_leaves_it_alone
    open_app
    tell 'title', 'focus'
    tell 'title', "type 'Dune'"
    tell 'price', 'focus'
    assert_equal 0, control( 'title' ).view.updates
  end


  # ---------------------------------------------------------------------
  #    An alias value
  # ---------------------------------------------------------------------

  def test_an_alias_value_shows_and_follows_its_target
    open_app
    assert_equal 'Ada', shown( 'linked' )
    run_cmd "put 'Grace' into data.name"
    assert_equal 'Grace', shown( 'linked' )
  end

  def test_typing_writes_through_the_alias
    open_app
    tell 'linked', "type 'Grace'"
    assert_equal 'Grace', obj( 'data.name' ).value
    assert_equal 'data.name', control( 'linked' ).find_child( 'value' ).value
    assert_equal 0, control( 'linked' ).view.updates
    assert_equal 'Grace', control( 'linked_echo' ).view.settings[ :text ]
  end

  def test_repointing_the_alias_replaces_typing
    open_app
    tell 'linked', "type 'Grace'"
    run_cmd "put 'log' into w.content.elements.linked.value*"
    assert_equal '', shown( 'linked' )
  end

  def test_typing_with_no_target_is_an_error
    open_app APP.sub( 'value [alias] : data.name', 'value [alias] :' )
    run_cmd 'eval true'
    tell 'linked', "type 'Grace'"
    assert_match( /Could not set the value of .*linked: its value points to nothing/, @engine.heap.error.value )
    assert_equal false, @engine.heap.it.value
  end


  # ---------------------------------------------------------------------
  #    Focus
  # ---------------------------------------------------------------------

  def test_focus_events
    open_app
    tell 'title', 'focus'
    assert_equal 'in', log
    tell 'price', 'focus'
    assert_equal 'in out', log
  end

  def test_repeated_focus_events_run_once
    open_app
    title = control( 'title' )
    2.times { title.view_focused }
    2.times { title.view_blurred }
    assert_equal 'in out', log
  end

  def test_closing_does_not_run_on_lose_focus_and_reopening_starts_again
    open_app
    tell 'title', 'focus'
    run_cmd 'tell w to close'
    assert_equal 'in', log
    run_cmd 'tell w to open'
    tell 'title', 'focus'
    assert_equal 'in in', log
  end


  # ---------------------------------------------------------------------
  #    Enter
  # ---------------------------------------------------------------------

  def test_enter_runs_on_submit_not_the_default_button
    open_app
    tell 'search', 'press_enter'
    assert_equal 'submit', log
  end

  def test_enter_without_on_submit_clicks_the_default_button
    open_app
    tell 'price', 'press_enter'
    assert_equal 'save', log
  end

  def test_enter_does_not_click_a_disabled_or_hidden_default_button
    open_app
    tell 'save', 'disable'
    tell 'price', 'press_enter'
    tell 'save', 'enable'
    tell 'save', 'hide'
    tell 'price', 'press_enter'
    assert_empty log
  end

  def test_enter_with_no_default_button_does_nothing
    open_app APP.sub( 'default [bool] : true', 'default [bool] : false' )
    tell 'price', 'press_enter'
    assert_empty log
  end

  def test_a_link_look_button_is_never_the_default
    open_app APP.sub( 'default [bool] : true', "default [bool] : true\n        look [string] : link" )
    assert_nil obj( 'w' ).default_button
  end

  def test_enter_in_a_multiline_field_is_a_new_line
    open_app
    tell 'notes', 'press_enter'
    assert_equal "one\n", control( 'notes' ).find_child_value( 'value' )
    assert_empty log
  end

  def test_on_submit_in_a_multiline_field_warns
    source = APP.sub( 'multiline [bool] : true', "multiline [bool] : true\n        on_submit [script] :" )
    warnings = capture_warnings { open_app source }
    assert_equal 1, warnings.size
    assert_match( /notes: on_submit is not used in a multiline field/, warnings.first )
  end


  # ---------------------------------------------------------------------
  #    When a person couldn't
  # ---------------------------------------------------------------------

  def test_acting_on_a_closed_field_is_an_error
    start_app
    { "type 'x'" => 'type into', 'press_enter' => 'press enter in', 'focus' => 'focus' }.each do |msg, words|
      tell 'title', msg
      assert_match( /Could not #{words} .*title: its window isn't open/, @engine.heap.error.value )
      assert_equal false, @engine.heap.it.value
    end
  end

  def test_typing_in_a_disabled_field_is_an_error
    open_app
    tell 'title', 'disable'
    tell 'title', "type 'x'"
    assert_match( /it is disabled/, @engine.heap.error.value )
    assert_equal 'Emma', shown( 'title' )
  end

  def test_typing_in_a_field_in_a_disabled_panel_is_an_error
    open_app
    run_cmd 'tell w.content to disable'
    tell 'title', "type 'x'"
    assert_match( /it is disabled/, @engine.heap.error.value )
  end

  def test_typing_in_a_hidden_field_is_an_error
    open_app
    tell 'title', 'hide'
    tell 'title', "type 'x'"
    assert_match( /it is hidden/, @engine.heap.error.value )
  end

end
