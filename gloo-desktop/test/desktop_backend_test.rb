# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'

class DesktopBackendTest < BaseEngineTest

  #
  # A stand-in app: counts what the backend calls.
  #
  class CountingApp

    attr_reader :starts, :beats, :endings

    def initialize
      @starts = 0
      @beats = 0
      @endings = 0
    end

    def loop_ending
      @endings += 1
    end

    def loop_started
      @starts += 1
    end

    def beat
      @beats += 1
    end

  end

  def teardown
    DesktopBackend.use( nil )
    super
  end

  #
  # Pretend gloo is in the given mode.
  #
  def in_mode( mode )
    @engine.instance_variable_set( :@mode, mode )
  end


  # ---------------------------------------------------------------------
  #    Choosing a backend
  # ---------------------------------------------------------------------

  def test_wx_outside_test_mode
    in_mode Gloo::App::Mode::APP
    assert_instance_of DesktopBackend::WxBackend, DesktopBackend.create( @engine )
  end

  def test_fake_in_test_mode
    in_mode Gloo::App::Mode::TEST
    assert_instance_of DesktopBackend::FakeBackend, DesktopBackend.create( @engine )
  end

  def test_use_chooses
    in_mode Gloo::App::Mode::APP
    DesktopBackend.use( DesktopBackend::FAKE )
    assert_instance_of DesktopBackend::FakeBackend, DesktopBackend.create( @engine )
  end

  def test_use_nil_goes_back_to_the_mode
    DesktopBackend.use( DesktopBackend::FAKE )
    DesktopBackend.use( nil )
    in_mode Gloo::App::Mode::APP
    assert_instance_of DesktopBackend::WxBackend, DesktopBackend.create( @engine )
  end


  # ---------------------------------------------------------------------
  #    The fake backend
  # ---------------------------------------------------------------------

  def test_fake_is_available
    b = DesktopBackend::FakeBackend.new( @engine )
    assert b.available?
    assert_nil b.unavailable_reason
  end

  def test_fake_does_not_block
    refute DesktopBackend::FakeBackend.new( @engine ).blocks?
  end

  def test_fake_loop_starts_the_app_and_keeps_running
    b = DesktopBackend::FakeBackend.new( @engine )
    app = CountingApp.new
    b.run_loop( app )
    assert_equal 1, app.starts
    assert b.running?
  end

  def test_fake_stop_twice
    b = DesktopBackend::FakeBackend.new( @engine )
    app = CountingApp.new
    b.run_loop( app )
    b.stop_loop
    b.stop_loop
    refute b.running?
    assert_equal 1, app.endings
  end

  def test_fake_loop_can_run_again
    b = DesktopBackend::FakeBackend.new( @engine )
    app = CountingApp.new
    b.run_loop( app )
    b.stop_loop
    refute b.loop_ran?
    b.run_loop( app )
    assert_equal 2, app.starts
  end

  def test_fake_beat_only_while_running
    b = DesktopBackend::FakeBackend.new( @engine )
    app = CountingApp.new
    b.run_loop( app )
    b.beat
    b.stop_loop
    b.beat
    assert_equal 1, app.beats
  end


  # ---------------------------------------------------------------------
  #    The wx backend (what can be checked without running wx's loop)
  # ---------------------------------------------------------------------

  def test_wx_blocks
    assert DesktopBackend::WxBackend.new( @engine ).blocks?
  end

  def test_wx_not_running_before_its_loop
    refute DesktopBackend::WxBackend.new( @engine ).running?
  end

  def test_wx_loop_ran_is_for_the_whole_process
    saved = DesktopBackend::WxBackend.instance_variable_get( :@loop_ran )
    DesktopBackend::WxBackend.loop_ran!
    assert DesktopBackend::WxBackend.new( @engine ).loop_ran?
  ensure
    DesktopBackend::WxBackend.instance_variable_set( :@loop_ran, saved )
  end

  def test_wx_stop_before_its_loop_is_harmless
    b = DesktopBackend::WxBackend.new( @engine )
    b.stop_loop
    refute b.running?
  end

  def test_wx_available_or_says_why
    b = DesktopBackend::WxBackend.new( @engine )
    if b.available?
      assert_nil b.unavailable_reason
    else
      refute_empty b.unavailable_reason.to_s
    end
  end

  def test_wx_ctrl_c_in_gloo_is_noted
    b = DesktopBackend::WxBackend.new( @engine )
    b.run_gloo { raise Interrupt }
    assert b.instance_variable_get( :@interrupted )
  ensure
    trap( 'INT', 'DEFAULT' )
  end

  def test_wx_error_in_gloo_is_reported
    b = DesktopBackend::WxBackend.new( @engine )
    errors = capture_errors { b.run_gloo { raise 'boom' } }
    assert_equal [ 'boom' ], errors
    refute b.instance_variable_get( :@interrupted )
  ensure
    trap( 'INT', 'DEFAULT' )
  end

  def test_wx_ctrl_c_goes_back_to_ruby_while_gloo_runs
    b = DesktopBackend::WxBackend.new( @engine )
    inside = nil
    b.run_gloo { inside = trap( 'INT', 'DEFAULT' ) }
    assert_equal 'DEFAULT', inside
    # Afterwards, Ctrl-C is only noted again.
    assert_kind_of Proc, trap( 'INT', 'DEFAULT' )
  end

  # wxRuby's call_after can crash the app (see WxBackend#later).
  def test_the_wx_backend_never_uses_call_after
    lib = File.expand_path( '../lib', __dir__ )
    users = Dir[ "#{lib}/**/*.rb" ].select { |f| File.read( f ).include?( '.call_after' ) }
    assert_empty users
  end

end
