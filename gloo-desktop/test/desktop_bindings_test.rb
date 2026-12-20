# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# Binding through an alias: a followed setting that's an alias shows
# its target's value and follows it while the window is open, on the
# fake backend.
#
class DesktopBindingsTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    d [desktop] :
    data [can] :
      count [int] : 3
      other [int] : 7
      name [string] : Books
      ready [bool] : true
      showing [bool] : true
    w [window] :
      title [alias] : data.name
      content [panel] :
        elements [can] :
          count [label] :
            text [alias] : data.count
          again [label] :
            text [alias] : data.count
          plain [label] :
            text [string] : Plain
          go [button] :
            label [string] : Go
            enabled [alias] : data.ready
          note [label] :
            text [string] : Note
            visible [alias] : data.showing
  GLOO

  #
  # Start the app and open the window.
  #
  def open_app( source = APP )
    start_app source
    run_cmd 'tell w to open'
  end

  #
  # A control's view, by its name in the window's content elements.
  #
  def control( name )
    return obj( "w.content.elements.#{name}" ).view
  end

  #
  # The running desktop's bindings.
  #
  def bindings
    return obj( 'd' ).bindings
  end


  # ---------------------------------------------------------------------
  #    Following the target
  # ---------------------------------------------------------------------

  def test_a_bound_label_shows_its_target
    open_app
    assert_equal '3', control( 'count' ).settings[ :text ]
  end

  def test_a_bound_label_follows_its_target
    open_app
    run_cmd 'put 4 into data.count'
    assert_equal '4', control( 'count' ).settings[ :text ]
    assert_equal 1, control( 'count' ).updates
  end

  def test_every_control_bound_to_a_target_follows_it
    open_app
    run_cmd 'put 5 into data.count'
    assert_equal '5', control( 'again' ).settings[ :text ]
    assert_equal 0, control( 'plain' ).updates
  end

  def test_other_changes_are_not_followed
    open_app
    run_cmd 'put 8 into data.other'
    assert_equal 0, control( 'count' ).updates
  end

  def test_a_bound_enabled_is_followed
    open_app
    assert control( 'go' ).settings[ :enabled ]
    run_cmd 'put false into data.ready'
    refute control( 'go' ).settings[ :enabled ]
  end

  def test_a_bound_visible_is_followed
    open_app
    run_cmd 'put false into data.showing'
    refute control( 'note' ).settings[ :visible ]
  end

  def test_a_bound_window_title_is_followed
    open_app
    assert_equal 'Books', obj( 'w' ).view.settings[ :title ]
    run_cmd "put 'Quotes' into data.name"
    assert_equal 'Quotes', obj( 'w' ).view.settings[ :title ]
  end


  # ---------------------------------------------------------------------
  #    Pointing the alias somewhere new
  # ---------------------------------------------------------------------

  def test_repointing_shows_the_new_target
    open_app
    run_cmd "put 'data.other' into w.content.elements.count.text*"
    assert_equal '7', control( 'count' ).settings[ :text ]
  end

  def test_repointing_follows_the_new_target_not_the_old
    open_app
    run_cmd "put 'data.other' into w.content.elements.count.text*"
    updates = control( 'count' ).updates
    run_cmd 'put 4 into data.count'
    assert_equal updates, control( 'count' ).updates
    run_cmd 'put 9 into data.other'
    assert_equal '9', control( 'count' ).settings[ :text ]
  end

  def test_repointing_to_a_missing_target_warns_and_shows_blank
    open_app
    warnings = capture_warnings { run_cmd "put 'data.nope' into w.content.elements.count.text*" }
    assert_equal 1, warnings.size
    assert_match( /w\.content\.elements\.count: its text shows blank\. Object 'data\.nope' was not found\./, warnings.first )
    assert_equal '', control( 'count' ).settings[ :text ]
  end


  # ---------------------------------------------------------------------
  #    A missing or blank target
  # ---------------------------------------------------------------------

  def test_a_missing_target_warns_and_shows_blank
    source = APP.sub( 'text [alias] : data.count', 'text [alias] : data.missing' )
    warnings = capture_warnings { open_app source }
    assert_equal 1, warnings.size
    assert_match( /count: its text shows blank\. Object 'data\.missing' was not found\./, warnings.first )
    assert_equal '', control( 'count' ).settings[ :text ]
  end

  def test_a_blank_alias_does_not_warn
    source = APP.sub( 'text [alias] : data.count', 'text [alias] :' )
    warnings = capture_warnings { open_app source }
    assert_empty warnings
  end

  def test_a_target_found_later_is_followed_once_pointed_again
    source = APP.sub( 'text [alias] : data.count', 'text [alias] :' )
    open_app source
    run_cmd "put 'data.other' into w.content.elements.count.text*"
    run_cmd 'put 6 into data.other'
    assert_equal '6', control( 'count' ).settings[ :text ]
  end


  # ---------------------------------------------------------------------
  #    Closing
  # ---------------------------------------------------------------------

  def test_closing_forgets_the_bindings
    open_app
    assert_equal 5, bindings.count
    view = control( 'count' )
    run_cmd 'tell w to close'
    assert_equal 0, bindings.count
    run_cmd 'put 4 into data.count'
    assert_equal 0, view.updates
  end

  def test_a_reopened_window_follows_again
    open_app
    run_cmd 'tell w to close'
    run_cmd 'tell w to open'
    run_cmd 'put 4 into data.count'
    assert_equal '4', control( 'count' ).settings[ :text ]
    assert_equal 5, bindings.count
  end

end
