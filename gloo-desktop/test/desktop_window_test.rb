# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'tmpdir'

#
# Windows, panels, labels and buttons, on the fake backend.
#
class DesktopWindowTest < BaseEngineTest

  # A desktop and a window whose scripts note what ran, in order, in
  # log. Each test loads it, then changes what it needs.
  APP = <<~GLOO.freeze
    log [text] :
    d [desktop] :
      on_last_window [script] :
        put log + 'last ' into log
    hello [window] :
      title [string] : Hello
      width [int] : 300
      height [int] : 150
      on_open [script] :
        put log + 'open ' into log
      on_shown [script] :
        put log + 'shown ' into log
      on_closing [script] :
        check hello for open?
        put log + 'closing(' + it + ') ' into log
      on_closed [script] :
        check hello for open?
        put log + 'closed(' + it + ') ' into log
      content [panel] :
        elements [can] :
          greeting [label] :
            text [string] : Hello from gloo
          greet [button] :
            label [string] : Say hello
            on_click [script] :
              put log + 'click ' into log
  GLOO

  def setup
    super
    DesktopBackend.use( DesktopBackend::FAKE )
  end

  def teardown
    DesktopBackend.use( nil )
    super
  end

  #
  # Run a gloo command.
  #
  def run_cmd( cmd )
    @engine.parser.parse_immediate( cmd ).run
  end

  #
  # Load gloo source, as if from a file.
  #
  def load_gloo( source = APP )
    Dir.mktmpdir do |dir|
      path = File.join( dir, 'app.gloo' )
      File.write( path, source )
      run_cmd "load #{path}"
    end
  end

  #
  # Load the app and start the desktop.
  #
  def start_app( source = APP )
    load_gloo source
    run_cmd 'tell d to start'
  end

  #
  # Find an object by path.
  #
  def obj( path )
    return Gloo::Core::Pn.new( @engine, path ).resolve
  end

  #
  # What the scripts noted.
  #
  def log
    return obj( 'log' ).value
  end

  #
  # Clear what the scripts noted.
  #
  def clear_log
    obj( 'log' ).set_value( '' )
  end

  #
  # The open window's view.
  #
  def view
    return obj( 'hello' ).view
  end


  # ---------------------------------------------------------------------
  #    The types
  # ---------------------------------------------------------------------

  def test_typenames
    assert_equal 'window', DesktopWindow.typename
    assert_equal 'win', DesktopWindow.short_typename
    assert_equal 'panel', DesktopPanel.typename
    assert_equal 'label', DesktopLabel.typename
    assert_equal 'button', DesktopButton.typename
    assert_equal 'btn', DesktopButton.short_typename
  end

  def test_find_types
    %w[window win panel label button btn].each { |name| assert @dic.find_obj( name ), name }
  end

  def test_doc_data
    [ DesktopWindow, DesktopPanel, DesktopLabel, DesktopButton ].each do |type|
      data = type.doc_data
      assert_equal type.typename, data[ :name ]
      assert_equal type.short_typename, data[ :shortcut ]
      refute_empty data[ :examples ]
    end
  end

  def test_messages
    assert_empty %w[open close open?] - DesktopWindow.messages
    assert_includes DesktopButton.messages, 'click'
  end

  def test_window_default_children
    run_cmd 'create w as window'
    %w[title width height resizable content content.layout content.elements].each do |child|
      assert obj( "w.#{child}" ), child
    end
    assert_kind_of DesktopPanel, obj( 'w.content' )
  end

  def test_control_default_children
    run_cmd 'create l as label'
    run_cmd 'create b as button'
    assert obj( 'l.text' )
    assert obj( 'b.label' )
    assert obj( 'b.on_click' )
  end


  # ---------------------------------------------------------------------
  #    Opening
  # ---------------------------------------------------------------------

  def test_open_before_the_desktop_starts_is_an_error
    load_gloo
    errors = capture_errors { run_cmd 'tell hello to open' }
    assert_equal 1, errors.size
    assert_includes errors.first, "the desktop isn't running"
    refute obj( 'hello' ).open?
    assert_equal '', log
  end

  def test_open_runs_on_open_then_on_shown
    start_app
    run_cmd 'tell hello to open'
    assert_equal 'open shown ', log
    assert obj( 'hello' ).open?
  end

  def test_open_shows_the_settings
    start_app
    run_cmd 'tell hello to open'
    assert_equal( { title: 'Hello', width: 300, height: 150, resizable: true }, view.settings )
  end

  def test_open_builds_the_controls
    start_app
    run_cmd 'tell hello to open'
    panel = view.root.children.first
    assert_equal :panel, panel.kind
    assert_equal [ :label, :button ], panel.children.map( &:kind )
    assert_equal 'Hello from gloo', panel.children[ 0 ].settings[ :text ]
    assert_equal 'Say hello', panel.children[ 1 ].settings[ :label ]
  end

  def test_settings_default
    start_app "d [desktop] :\nplain [window] :\n"
    run_cmd 'tell plain to open'
    settings = obj( 'plain' ).view.settings
    assert_equal 'plain', settings[ :title ]
    assert_equal DesktopWindow::DEFAULT_WIDTH, settings[ :width ]
    assert_equal DesktopWindow::DEFAULT_HEIGHT, settings[ :height ]
    assert settings[ :resizable ]
  end

  def test_not_resizable
    start_app "d [desktop] :\nfixed [window] :\n  resizable [bool] : false\n"
    run_cmd 'tell fixed to open'
    refute obj( 'fixed' ).view.settings[ :resizable ]
  end

  def test_open_again_brings_it_to_the_front
    start_app
    run_cmd 'tell hello to open'
    first_view = view
    run_cmd 'tell hello to open'
    assert_same first_view, view
    assert_equal 1, view.front_count
    assert_equal 'open shown ', log
  end

  def test_open_question
    start_app
    run_cmd 'check hello for open?'
    assert_equal false, @engine.heap.it.value
    run_cmd 'tell hello to open'
    run_cmd 'check hello for open?'
    assert_equal true, @engine.heap.it.value
  end

  def test_an_unknown_layout_warns
    start_app "d [desktop] :\nw [window] :\n  content [panel] :\n    layout [string] : sideways\n"
    warnings = capture_warnings { run_cmd 'tell w to open' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, "'sideways' is not a layout"
    assert_equal 'vertical', obj( 'w' ).view.root.children.first.settings[ :layout ]
  end

  def test_an_element_that_is_not_a_control_warns
    start_app "d [desktop] :\nw [window] :\n  content [panel] :\n    elements [can] :\n      s [string] : x\n      l [label] :\n"
    warnings = capture_warnings { run_cmd 'tell w to open' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, 'is not a control'
    assert_equal [ :label ], obj( 'w' ).view.root.children.first.children.map( &:kind )
  end

  def test_panels_nest
    start_app "d [desktop] :\nw [window] :\n  content [panel] :\n    elements [can] :\n      inner [panel] :\n        elements [can] :\n          l [label] :\n"
    run_cmd 'tell w to open'
    inner = obj( 'w' ).view.root.children.first.children.first
    assert_equal :panel, inner.kind
    assert_equal [ :label ], inner.children.map( &:kind )
  end


  # ---------------------------------------------------------------------
  #    Closing
  # ---------------------------------------------------------------------

  def test_close_runs_closing_while_open_then_closed
    start_app
    run_cmd 'tell hello to open'
    clear_log
    run_cmd 'tell hello to close'
    assert_equal 'closing(true) closed(false) last ', log
    refute obj( 'hello' ).open?
  end

  def test_the_close_button_closes_the_same_way
    start_app
    run_cmd 'tell hello to open'
    clear_log
    view.close
    assert_equal 'closing(true) closed(false) last ', log
  end

  def test_close_a_closed_window_does_nothing
    start_app
    run_cmd 'tell hello to close'
    refute @engine.error?
    assert_equal '', log
  end

  def test_reopen_runs_on_open_again
    start_app
    run_cmd 'tell hello to open'
    run_cmd 'tell hello to close'
    clear_log
    run_cmd 'tell hello to open'
    assert_equal 'open shown ', log
  end

  def test_last_window_waits_for_the_last_one
    start_app "log [text] :\nd [desktop] :\n  on_last_window [script] :\n    put log + 'last ' into log\na [window] :\nb [window] :\n"
    run_cmd 'tell a to open'
    run_cmd 'tell b to open'
    run_cmd 'tell a to close'
    assert_equal '', log
    run_cmd 'tell b to close'
    assert_equal 'last ', log
  end

  def test_the_desktop_keeps_its_open_windows
    start_app "d [desktop] :\na [window] :\nb [window] :\n"
    run_cmd 'tell a to open'
    run_cmd 'tell b to open'
    assert_equal [ obj( 'a' ), obj( 'b' ) ], obj( 'd' ).open_windows
    run_cmd 'tell a to close'
    assert_equal [ obj( 'b' ) ], obj( 'd' ).open_windows
  end

  def test_stopping_closes_the_windows_without_last_window
    start_app
    run_cmd 'tell hello to open'
    clear_log
    run_cmd 'tell d to stop'
    assert_equal 'closing(true) closed(false) ', log
    refute obj( 'hello' ).open?
  end


  # ---------------------------------------------------------------------
  #    The desktop's first window
  # ---------------------------------------------------------------------

  def test_first_window_opens_after_on_start
    start_app "log [text] :\nd [desktop] :\n  first_window [alias] : w\n  on_start [script] :\n    put log + 'start ' into log\n" \
              "w [window] :\n  on_open [script] :\n    put log + 'open ' into log\n"
    assert obj( 'w' ).open?
    assert_equal 'start open ', log
  end

  def test_first_window_not_a_window_is_an_error
    load_gloo
    obj( 'd' ).add_child( alias_to( 'first_window', 'log' ) )
    errors = capture_errors { run_cmd 'tell d to start' }
    assert_equal [ "Could not open the first window: 'log' is not a window." ], errors
  end

  #
  # An alias with the given name, pointing at the path.
  #
  def alias_to( name, path )
    a = Gloo::Objs::Alias.new( @engine )
    a.name = name
    a.set_value path
    return a
  end


  # ---------------------------------------------------------------------
  #    Buttons
  # ---------------------------------------------------------------------

  def test_click_runs_on_click
    start_app
    run_cmd 'tell hello to open'
    clear_log
    run_cmd 'tell hello.content.elements.greet to click'
    assert_equal 'click ', log
  end

  def test_click_when_the_window_is_closed_is_an_error
    start_app
    errors = capture_errors { run_cmd 'tell hello.content.elements.greet to click' }
    assert_equal [ "Could not click hello.content.elements.greet: its window isn't open." ], errors
  end

  def test_click_after_the_window_closed_is_an_error
    start_app
    run_cmd 'tell hello to open'
    run_cmd 'tell hello to close'
    errors = capture_errors { run_cmd 'tell hello.content.elements.greet to click' }
    assert_equal 1, errors.size
  end

  def test_an_error_in_on_click_is_reported_and_the_window_carries_on
    start_app
    obj( 'hello.content.elements.greet.on_click' ).set_value( 'show no.such.thing' )
    run_cmd 'tell hello to open'
    errors = capture_errors { run_cmd 'tell hello.content.elements.greet to click' }
    assert_equal 1, errors.size
    assert obj( 'hello' ).open?
  end

  def test_button_label_defaults_to_its_name
    start_app "d [desktop] :\nw [window] :\n  content [panel] :\n    elements [can] :\n      go [button] :\n"
    run_cmd 'tell w to open'
    assert_equal 'go', obj( 'w' ).view.root.children.first.children.first.settings[ :label ]
  end

end
