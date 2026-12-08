# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The fake desktop backend: no screen and no toolkit (Design Q10).
# Its loop doesn't block: run_loop runs the app's on_start and returns
# with the loop still "running", so a gloo test can go on to click,
# type and check values, and end with `tell desktop to stop`.
#
# Windows and controls are FakeWindowView and FakeControlView: no
# screen, and every event happens at once.
#
# Unlike wx's, its loop can run again once it has stopped, so every
# test can start its own desktop. It has no heartbeat of its own; a
# unit test can call beat.
#

module DesktopBackend
  class FakeBackend

    #
    # Set up the fake backend.
    #
    def initialize( engine )
      @engine = engine
      @running = false
    end

    #
    # The fake backend always runs.
    #
    def available?
      return true
    end

    #
    # Never unavailable.
    #
    def unavailable_reason
      return nil
    end

    #
    # The fake loop doesn't block: run_loop returns at once.
    #
    def blocks?
      return false
    end

    #
    # The fake loop can run any number of times.
    #
    def loop_ran?
      return false
    end

    #
    # Is the fake loop running?
    #
    def running?
      return @running
    end

    #
    # Start the fake loop: the app's on_start runs, then it returns,
    # with the loop still running until stop_loop.
    #
    def run_loop( app )
      @app = app
      @running = true
      @app.loop_started
    end

    #
    # One heartbeat, as the real loop would give, for a unit test.
    # Nothing if the loop isn't running.
    #
    def beat
      @app.beat if @running
    end

    #
    # Stop the fake loop: the app closes its windows first, as in the
    # real loop. Safe to call twice.
    #
    def stop_loop
      return unless @running

      @app.loop_ending
      @running = false
    end

    #
    # Make a window (not shown yet) for its owner, the [window] object.
    #
    def open_window( owner, **settings )
      return FakeWindowView.new( owner, settings )
    end

  end
end
