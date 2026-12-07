# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The wx desktop backend: wxRuby3 (Design Q5). wx owns the main loop,
# and gloo runs inside it (Design Q6): the app's on_start when the loop
# starts, then a heartbeat every HEARTBEAT_MS that runs timers, queued
# work and the debugging prompt.
#
# What the prototype found (~/gloo/extensions/desktop_spike), and how
# it's handled here:
#   - wx's loop runs once per process: a second run crashes Ruby. So
#     loop_ran? is for the whole process, and the app refuses to start
#     again.
#   - wx reads ARGV and rejects what it doesn't know (eg. a gloo file
#     name): gloo's params are hidden while it starts.
#   - Ctrl-C raised inside wx's own code escapes as a raw backtrace and
#     ends the process. So while the loop runs, Ctrl-C is only noted
#     (with_ctrl_c_noted), and the next beat ends the loop; Interrupt is
#     raised once wx has returned, where gloo reports it. While gloo
#     itself runs (on_start, a beat), Ctrl-C goes back to Ruby
#     (with_ctrl_c), so it stops that script, the gloo way.
#
# The loop stays up with no window open, until it's stopped (Design
# Q8: gloo-desktop never quits on its own).
#
# wx is required only when the loop is about to run (available?), so
# loading the library, and the fake backend, don't need it.
#

module DesktopBackend
  class WxBackend

    # The wx timer id of the heartbeat.
    HEARTBEAT_TIMER_ID = 1001

    #
    # Has wx's loop run in this process? It can run only once.
    #
    def self.loop_ran?
      return @loop_ran ? true : false
    end

    #
    # Note that wx's loop has run in this process.
    #
    def self.loop_ran!
      @loop_ran = true
    end

    #
    # Set up the wx backend.
    #
    def initialize( engine )
      @engine = engine
      @running = false
      @interrupted = false
    end

    #
    # Can wx be loaded? (wxRuby3 installed, and its ready-built
    # package set up.)
    #
    def available?
      require 'wx'
      return true
    rescue LoadError, StandardError => e
      @unavailable_reason = e.message
      return false
    end

    #
    # Why wx can't be loaded, after available? said it can't.
    #
    def unavailable_reason
      return @unavailable_reason
    end

    #
    # wx's loop blocks: run_loop returns when the loop ends.
    #
    def blocks?
      return true
    end

    #
    # Has wx's loop already run in this process?
    #
    def loop_ran?
      return WxBackend.loop_ran?
    end

    #
    # Is wx's loop running?
    #
    def running?
      return @running
    end

    #
    # Run wx's main loop, with the app's on_start inside it, until it's
    # stopped. Raises Interrupt afterwards if Ctrl-C ended it.
    #
    def run_loop( app )
      @app = app
      WxBackend.loop_ran!
      @interrupted = false
      @stop_requested = false
      saved_argv = hide_argv
      old_trap = trap( 'INT' ) { note_interrupt }
      @running = true
      @engine.log.debug 'desktop: wx main loop starting'
      start_wx( saved_argv )
      @engine.log.debug 'desktop: wx main loop ended'
      raise Interrupt if @interrupted
    ensure
      @running = false
      trap( 'INT', old_trap || 'DEFAULT' )
      ARGV.replace( saved_argv ) if saved_argv
    end

    #
    # End wx's loop. Safe to call twice, and after the loop has ended:
    # wx objects are never touched once it's over.
    #
    def stop_loop
      return unless @running

      # Asked before wx's loop has begun (eg. from on_start), wx would
      # ignore the exit: the next beat asks again.
      @stop_requested = true
      ::Wx.get_app&.exit_main_loop
    end


    # ---------------------------------------------------------------------
    #    The loop
    # ---------------------------------------------------------------------

    private

    #
    # Take gloo's params out of ARGV while wx starts (wx rejects what it
    # doesn't know). Returns them, to put back.
    #
    def hide_argv
      saved = ARGV.dup
      ARGV.clear
      return saved
    end

    #
    # Start wx: its loop runs until it's stopped. (wx runs the block
    # with its app as self, so it only calls back.)
    #
    def start_wx( saved_argv )
      backend = self
      ::Wx::App.run do
        backend.loop_init( saved_argv )
        true
      end
    end

    public

    #
    # Called by wx as its loop starts: put gloo's params back, keep the
    # loop up with no windows, start the heartbeat, and run the app's
    # on_start.
    #
    def loop_init( saved_argv )
      ARGV.replace( saved_argv )
      ::Wx.get_app.set_exit_on_frame_delete( false )
      start_heartbeat
      with_ctrl_c { @app.loop_started }
    end

    private

    #
    # A beat every HEARTBEAT_MS: the app's beat (timers, queued work, the
    # debugging prompt), or, after Ctrl-C or stop_loop, the end of the
    # loop.
    #
    def start_heartbeat
      wx_app = ::Wx.get_app
      @heartbeat = ::Wx::Timer.new( wx_app, HEARTBEAT_TIMER_ID )
      wx_app.evt_timer( HEARTBEAT_TIMER_ID ) { heartbeat }
      @heartbeat.start( HEARTBEAT_MS )
    end

    #
    # One beat.
    #
    def heartbeat
      return end_loop if @interrupted || @stop_requested

      with_ctrl_c { @app.beat }
    end

    #
    # End wx's loop now: no more beats.
    #
    def end_loop
      @heartbeat.stop
      ::Wx.get_app.exit_main_loop
    end


    # ---------------------------------------------------------------------
    #    Ctrl-C
    # ---------------------------------------------------------------------

    #
    # Ctrl-C while wx's loop runs: just note it (a signal handler
    # shouldn't call into wx); the next beat ends the loop.
    #
    def note_interrupt
      @interrupted = true
    end

    #
    # Run gloo (the block) with Ctrl-C given back to Ruby, so it stops
    # the script that's running (the app runs it inside
    # run_interruptible). An Interrupt that gets out, or any error, must
    # not reach wx's own code: Ctrl-C is noted (ending the loop), and an
    # error is reported the gloo way, so the loop carries on.
    #
    def with_ctrl_c
      trap( 'INT', 'DEFAULT' )
      yield
    rescue Interrupt
      note_interrupt
    rescue StandardError, ScriptError => e
      @engine.handle_exception e
    ensure
      trap( 'INT' ) { note_interrupt }
    end

  end
end
