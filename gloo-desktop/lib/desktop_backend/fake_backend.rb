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
      @question = nil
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
      settings[ :position ] ||= centred( settings )
      return FakeWindowView.new( owner, settings )
    end

    # The screens, the main one first. A test can plug in others.
    attr_writer :displays

    #
    # The part of each screen windows can use: one, unless a test says.
    #
    def displays
      return @displays ||= [ { x: 0, y: 25, width: 1440, height: 875 } ]
    end

    #
    # Where a window of this size is when it's centred on the main
    # screen.
    #
    def centred( settings )
      main = displays.first
      return [ main[ :x ] + ( ( main[ :width ] - settings[ :width ] ) / 2 ),
               main[ :y ] + ( ( main[ :height ] - settings[ :height ] ) / 2 ) ]
    end

    #
    # The menus in use (the menu bar's spec), and how many times they've
    # been set.
    #
    attr_reader :menus, :menus_set

    #
    # The names of the About boxes shown.
    #
    def abouts
      return @abouts ||= []
    end

    #
    # Use these menus from now on.
    #
    def set_menus( spec )
      @menus = spec
      @menus_set = ( @menus_set || 0 ) + 1
    end

    #
    # Choose a menu item, as a person would.
    #
    def choose( item )
      @app.menu_chosen( item )
    end

    #
    # Choose About, as a person would (for tests).
    #
    def choose_about
      @app.about_chosen
    end

    #
    # Choose Quit, as a person would (for tests).
    #
    def choose_quit
      @app.quit_chosen
    end

    #
    # Show a simple About box: noted, with no screen.
    #
    def show_about( name )
      abouts << name
    end

    #
    # The message boxes shown: [ title, text ].
    #
    def messages
      return @messages ||= []
    end

    #
    # Show a message box: noted, with no screen.
    #
    def show_message( title, text )
      messages << [ title, text ]
    end

    # The question that's open: { title:, text:, buttons: }, or nil.
    attr_reader :question

    # Can Save, and Revert, be chosen now?
    attr_reader :save_enabled, :revert_enabled

    #
    # Ask a question: it stays open until it's answered.
    #
    def ask( _view, title, text, buttons, &block )
      return if @question

      @question = { title: title, text: text, buttons: buttons }
      @on_answer = block
    end

    #
    # Answer the question, by a button's text. False if there's no
    # question, or it has no such button.
    #
    def answer( text )
      key = @question && @question[ :buttons ].key( text )
      return false unless key

      @question = nil
      @on_answer.call( key )
      return true
    end

    #
    # Can Save, and Revert, be chosen now?
    #
    def enable_save( save, revert )
      @save_enabled = save
      @revert_enabled = revert
    end

    #
    # Choose Save, as a person would (for tests).
    #
    def choose_save
      @app.save_chosen if @save_enabled
    end

    #
    # Choose Revert, as a person would (for tests).
    #
    def choose_revert
      @app.revert_chosen if @revert_enabled
    end

    #
    # The web pages opened.
    #
    def opened_urls
      return @opened_urls ||= []
    end

    #
    # Open a web page: noted, with no browser.
    #
    def open_url( url )
      opened_urls << url
      return true
    end

  end
end
