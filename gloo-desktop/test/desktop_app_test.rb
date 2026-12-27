# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'

class DesktopAppTest < BaseEngineTest

  #
  # A stand-in backend whose loop blocks, as wx's does: run_loop runs
  # on_start, then the given block (what happens while the loop runs),
  # and returns as if the loop had ended.
  #
  class BlockingBackend

    attr_reader :stops

    def initialize( loop_ran: false, available: true, &while_running )
      @loop_ran = loop_ran
      @available = available
      @while_running = while_running
      @running = false
      @stops = 0
    end

    def available?
      return @available
    end

    def unavailable_reason
      return 'no wx here'
    end

    def blocks?
      return true
    end

    def loop_ran?
      return @loop_ran
    end

    def running?
      return @running
    end

    def run_loop( app )
      @running = true
      app.loop_started
      @while_running&.call( app )
    ensure
      @running = false
    end

    def stop_loop
      @stops += 1
    end

    def set_menus( _spec ); end

    def enable_save( _save, _revert ); end

  end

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
  # Create a desktop object, d.
  #
  def create_desktop
    run_cmd 'create d as desktop'
    return @engine.heap.root.find_child( 'd' )
  end

  #
  # A desktop whose on_start counts the times it ran, in d_count.
  #
  def create_counting_desktop
    run_cmd 'create d_count as int : 0'
    d = create_desktop
    d.find_child( 'on_start' ).set_value( 'put d_count + 1 into d_count' )
    return d
  end

  #
  # How many times on_start ran.
  #
  def start_count
    return @engine.heap.root.find_child( 'd_count' ).value
  end

  #
  # Pretend gloo is in the given mode.
  #
  def in_mode( mode )
    @engine.instance_variable_set( :@mode, mode )
  end

  #
  # Start the desktop with the given backend in place of the real one.
  #
  def start_with( backend )
    replacing( DesktopBackend, :create, ->( _engine ) { backend } ) do
      run_cmd 'tell d to start'
    end
  end

  #
  # Replace an object's method with the given lambda while the block
  # runs (minitest 6 has no stub without minitest-mock).
  #
  def replacing( obj, meth, impl )
    original = obj.method( meth )
    obj.define_singleton_method( meth, &impl )
    yield
  ensure
    if original.owner == obj.singleton_class
      # It was a singleton method already (a module function): put it back.
      obj.define_singleton_method( meth, original )
    else
      obj.singleton_class.send( :remove_method, meth )
    end
  end

  #
  # Pretend a command was typed at the gloo > prompt.
  #
  def typed_at_prompt
    @engine.define_singleton_method( :at_prompt? ) { true }
  end


  # ---------------------------------------------------------------------
  #    The type
  # ---------------------------------------------------------------------

  def test_the_typename
    assert_equal 'desktop', DesktopApp.typename
  end

  def test_the_short_typename
    assert_equal 'desktop', DesktopApp.short_typename
  end

  def test_doc_data
    data = DesktopApp.doc_data
    assert_equal DesktopApp.typename, data[ :name ]
    assert_equal DesktopApp.short_typename, data[ :shortcut ]
    assert data[ :children ].any? { |c| c.start_with?( '{on_start}' ) }
    assert data[ :examples ].include?( 'tell app.desktop to start' )
  end

  def test_find_type
    assert @dic.find_obj( 'desktop' )
  end

  def test_messages
    msgs = DesktopApp.messages
    assert msgs.include?( 'start' )
    assert msgs.include?( 'stop' )
    assert msgs.include?( 'running?' )
  end

  def test_default_children
    d = create_desktop
    assert d.find_child( 'code' )
    assert d.find_child( 'name' )
    assert d.find_child( 'on_start' )
  end

  def test_app_kind
    assert_equal 'desktop', create_desktop.app_kind
  end

  def test_presenter
    assert DesktopInit.presenter?
  end


  # ---------------------------------------------------------------------
  #    Start and stop, fake backend
  # ---------------------------------------------------------------------

  def test_start_makes_it_the_running_app
    d = create_desktop
    run_cmd 'tell d to start'
    assert d.running_app?
    assert_equal 'desktop', @engine.running_app.kind
  end

  def test_start_runs_on_start
    create_counting_desktop
    run_cmd 'tell d to start'
    assert_equal 1, start_count
  end

  def test_running_after_start
    create_desktop
    run_cmd 'tell d to start'
    run_cmd 'check d for running?'
    assert_equal true, @engine.heap.it.value
  end

  def test_not_running_before_start
    create_desktop
    run_cmd 'check d for running?'
    assert_equal false, @engine.heap.it.value
  end

  def test_stop_ends_the_app
    d = create_desktop
    run_cmd 'tell d to start'
    run_cmd 'tell d to stop'
    refute d.running_app?
    assert_equal 'interpreter', @engine.running_app.kind
    run_cmd 'check d for running?'
    assert_equal false, @engine.heap.it.value
  end

  def test_stop_twice_is_harmless
    create_desktop
    run_cmd 'tell d to start'
    run_cmd 'tell d to stop'
    run_cmd 'tell d to stop'
    refute @engine.error?
  end

  def test_stop_before_start_is_harmless
    create_desktop
    run_cmd 'tell d to stop'
    refute @engine.error?
  end

  def test_start_again_after_stop
    create_counting_desktop
    run_cmd 'tell d to start'
    run_cmd 'tell d to stop'
    run_cmd 'tell d to start'
    assert_equal 2, start_count
  end

  def test_an_error_in_on_start_is_reported
    d = create_desktop
    d.find_child( 'on_start' ).set_value( 'show no_such_thing' )
    errors = capture_errors { run_cmd 'tell d to start' }
    refute_empty errors
    assert d.running_app?
  end

  def test_stopped_with_the_session
    d = create_desktop
    run_cmd 'tell d to start'
    @engine.reset_state
    refute d.running_app?
  end


  # ---------------------------------------------------------------------
  #    Refusing to start
  # ---------------------------------------------------------------------

  def test_start_twice_is_an_error
    create_counting_desktop
    run_cmd 'tell d to start'
    errors = capture_errors { run_cmd 'tell d to start' }
    assert_equal [ DesktopApp::ALREADY_RUNNING_ERR ], errors
    assert_equal 1, start_count
  end

  def test_start_in_script_mode_is_an_error
    create_counting_desktop
    in_mode Gloo::App::Mode::SCRIPT
    run_cmd 'eval true'
    errors = capture_errors { run_cmd 'tell d to start' }
    assert_equal 1, errors.size
    assert_equal false, @engine.heap.it.value
    assert errors.first.include?( "gloo --app" )
    assert_equal 0, start_count
    assert_equal 'interpreter', @engine.running_app.kind
  end

  def test_start_after_the_loop_has_run_is_an_error
    create_counting_desktop
    run_cmd 'eval true'
    errors = capture_errors { start_with( BlockingBackend.new( loop_ran: true ) ) }
    assert_equal [ DesktopApp::LOOP_RAN_ERR ], errors
    assert_equal false, @engine.heap.it.value
    assert_equal 0, start_count
  end

  def test_start_without_the_toolkit_is_an_error
    create_counting_desktop
    run_cmd 'eval true'
    errors = capture_errors { start_with( BlockingBackend.new( available: false ) ) }
    assert_equal false, @engine.heap.it.value
    assert_equal 1, errors.size
    assert errors.first.include?( 'no wx here' )
    assert_equal 0, start_count
  end


  # ---------------------------------------------------------------------
  #    A loop that blocks (as wx's does)
  # ---------------------------------------------------------------------

  def test_blocking_loop_runs_on_start
    create_counting_desktop
    in_mode Gloo::App::Mode::APP
    start_with( BlockingBackend.new )
    assert_equal 1, start_count
  end

  def test_blocking_loop_is_the_running_app_while_it_runs
    d = create_desktop
    in_mode Gloo::App::Mode::APP
    seen = nil
    start_with( BlockingBackend.new { seen = d.running_app? } )
    assert seen
  end

  def test_when_the_loop_ends_gloo_quits
    d = create_desktop
    in_mode Gloo::App::Mode::APP
    start_with( BlockingBackend.new )
    refute d.running_app?
    refute @engine.running
  end

  def test_started_from_the_prompt_it_returns_to_it
    d = create_desktop
    in_mode Gloo::App::Mode::APP
    typed_at_prompt
    start_with( BlockingBackend.new )
    refute d.running_app?
    assert @engine.running
  end

  def test_ctrl_c_ends_the_app_and_goes_on_up
    d = create_desktop
    in_mode Gloo::App::Mode::APP
    assert_raises( Interrupt ) do
      d.instance_variable_set( :@backend, BlockingBackend.new { raise Interrupt } )
      d.start
    end
    refute d.running_app?
    assert @engine.running
  end

  def test_stop_while_the_loop_runs_asks_the_backend
    create_desktop
    in_mode Gloo::App::Mode::APP
    backend = BlockingBackend.new { run_cmd 'tell d to stop' }
    start_with( backend )
    assert_operator backend.stops, :>=, 1
    assert_equal 'interpreter', @engine.running_app.kind
  end

  def test_quit_while_the_loop_runs_ends_it_and_gloo_quits
    # As in an event script (on_last_window, a button's on_click) or at
    # the debugging prompt (gloo 7.6).
    d = create_desktop
    in_mode Gloo::App::Mode::APP
    stopped_while_running = nil
    backend = BlockingBackend.new do
      run_cmd 'quit'
      # wx's loop would end now; the stand-in notes whether it was asked.
      stopped_while_running = backend.stops.positive?
    end
    start_with( backend )
    assert stopped_while_running
    refute d.running_app?
    refute @engine.running
  end

  def test_quit_means_quit_when_started_from_the_prompt
    # tell … to stop goes back to the gloo prompt; quit doesn't.
    d = create_desktop
    in_mode Gloo::App::Mode::APP
    typed_at_prompt
    stopped_while_running = nil
    backend = BlockingBackend.new do
      run_cmd 'quit'
      # wx's loop would end now; the stand-in notes whether it was asked.
      stopped_while_running = backend.stops.positive?
    end
    start_with( backend )
    assert stopped_while_running
    refute d.running_app?
    refute @engine.running
  end


  # ---------------------------------------------------------------------
  #    The heartbeat
  # ---------------------------------------------------------------------

  def test_beat_checks_the_clock_and_runs_queued_work
    d = create_desktop
    ran = []
    @engine.turns.add( :work ) { ran << :work }
    checked = false
    replacing( @engine.clock, :check, -> { checked = true } ) do
      d.beat
    end
    assert checked
    assert_equal [ :work ], ran
  end

  def test_beat_on_the_fake_backend
    d = create_desktop
    run_cmd 'tell d to start'
    ran = []
    @engine.turns.add( :work ) { ran << :work }
    d.instance_variable_get( :@backend ).beat
    assert_equal [ :work ], ran
  end

end
