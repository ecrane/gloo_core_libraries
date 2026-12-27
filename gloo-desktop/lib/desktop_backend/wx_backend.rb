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
#     (note_interrupt), and the next beat ends the loop; Interrupt is
#     raised once wx has returned, where gloo reports it. While gloo
#     itself runs (on_start, a beat), Ctrl-C goes back to Ruby
#     (run_gloo), so it stops that script, the gloo way.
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
    # The wx timer id of what's to be done later, and how long it waits.
    LATER_TIMER_ID = 1002
    LATER_MS = 1

    # The engine, for the views' warnings.
    attr_reader :engine

    # The app (the [desktop]) whose loop is running, for the menus.
    attr_reader :app

    # The window in front, or nil.
    attr_reader :front_view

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
      @later = []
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
    # Ask wx's loop to end. The next beat closes the open windows (their
    # scripts run inside the loop) and ends it. Safe to call twice, and
    # after the loop has ended: wx objects are never touched once it's
    # over.
    #
    def stop_loop
      return unless @running

      @stop_requested = true
    end

    #
    # Make a window (not shown yet) for its owner, the [window] object.
    #
    def open_window( owner, title:, width:, height:, resizable:, own_size:, position: nil )
      view = WxWindowView.new( self, owner, title: title, width: width, height: height, resizable: resizable, own_size: own_size,
                                position: position )
      window_views << view
      menus.attach( view.frame )
      return view
    end

    #
    # The part of each screen windows can use (not the menu bar or the
    # Dock), the main one first.
    #
    def displays
      all = Array.new( ::Wx::Display.get_count ) { |i| ::Wx::Display.new( i ) }
      main, others = all.partition( &:is_primary )
      return ( main + others ).map do |display|
        area = display.get_client_area
        { x: area.x, y: area.y, width: area.width, height: area.height }
      end
    end

    #
    # The windows open now.
    #
    def window_views
      return @window_views ||= []
    end

    #
    # A window came to the front.
    #
    def window_activated( view )
      @front_view = view
    end

    #
    # A window has gone.
    #
    def window_gone( view )
      window_views.delete( view )
      @front_view = nil if @front_view.equal?( view )
    end


    # ---------------------------------------------------------------------
    #    Menus
    # ---------------------------------------------------------------------

    #
    # Use these menus (the menu bar's spec): on every window, and on a
    # Mac, with none open.
    #
    def set_menus( spec )
      menus.set( spec )
    end

    #
    # Choose a menu item, as a person would.
    #
    def choose( item )
      menus.choose( item )
    end

    #
    # Show a simple About box with the app's name.
    #
    def show_about( name )
      info = ::Wx::AboutDialogInfo.new
      info.set_name( name.to_s )
      ::Wx.about_box( info )
    end

    #
    # Show a message box over the front window. Later, once gloo has
    # finished what it's doing: the box waits for a person, and timers
    # go on meanwhile.
    #
    def show_message( title, text )
      later do
        show_box( @front_view&.frame, title, text, ::Wx::OK | ::Wx::ICON_WARNING )
      end
    end

    #
    # Ask a question over the view's window. Later, as for a message box:
    # the script or event that asked has finished by then. The block gets
    # the answer.
    #
    def ask( view, title, text, buttons, &block )
      return if @asking

      @asking = true
      later do
        answer = ask_now( view.frame, title, text, buttons )
        @asking = false
        run_gloo { block.call( answer ) }
      end
    end

    #
    # Can Save, and Revert, be chosen now?
    #
    def enable_save( save, revert )
      menus.enable_save( save, revert )
    end

    #
    # Open a web page in the browser. True if it opened.
    #
    def open_url( url )
      return ::Wx.launch_default_browser( url )
    end

    #
    # The menus.
    #
    def menus
      return @menus ||= WxMenus.new( self )
    end


    # ---------------------------------------------------------------------
    #    The loop
    # ---------------------------------------------------------------------

    private

    #
    # Ask with a dialog, and give the answer: the key of the button.
    # Two buttons are wx's OK and Cancel, three its Yes, No and Cancel,
    # with our words.
    #
    def ask_now( frame, title, text, buttons )
      words = buttons.values
      style = words.size == 2 ? ::Wx::OK | ::Wx::CANCEL : ::Wx::YES_NO | ::Wx::CANCEL
      id = show_box( frame, title, text, style | ::Wx::ICON_WARNING ) do |dialog|
        words.size == 2 ? dialog.set_ok_cancel_labels( *words ) : dialog.set_yes_no_cancel_labels( *words )
      end
      return buttons.keys.first if [ ::Wx::ID_OK, ::Wx::ID_YES ].include?( id )

      return id == ::Wx::ID_NO ? buttons.keys[ 1 ] : buttons.keys.last
    end

    #
    # Show a message dialog and wait for a person. Gives the wx id of the
    # button. The loop can't end meanwhile (heartbeat).
    #
    def show_box( frame, title, text, style )
      @boxes = ( @boxes || 0 ) + 1
      dialog = ::Wx::MessageDialog.new( frame, title, ::Wx::MESSAGE_BOX_CAPTION_STR, style )
      dialog.set_extended_message( text )
      yield dialog if block_given?
      return dialog.show_modal
    ensure
      @boxes -= 1
      dialog&.destroy
    end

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
      ::Wx.get_app.evt_query_end_session { |event| session_ending( event ) }
      start_heartbeat
      make_later_timer
      run_gloo { @app.loop_started }
    end

    #
    # The Mac is logging out or shutting down, or Quit was chosen in the
    # Dock. With unsaved changes, say not yet, and ask as Quit does.
    #
    def session_ending( event )
      unsaved = false
      run_gloo { unsaved = @app.unsaved_documents.any? }
      return event.skip unless unsaved

      event.veto
      run_gloo { @app.quit_chosen }
    end

    #
    # Run gloo (the block) from inside wx's loop (on_start, a beat, a
    # window's or a control's event), with Ctrl-C given back to Ruby, so
    # it stops the script that's running (the app runs it inside
    # run_interruptible). An Interrupt that gets out, or any error, must
    # not reach wx's own code: Ctrl-C is noted (ending the loop), and an
    # error is reported the gloo way, so the loop carries on. A run
    # inside a run (a script that clicks a button) passes straight
    # through.
    #
    def run_gloo
      return yield if @in_gloo

      begin
        @in_gloo = true
        trap( 'INT', 'DEFAULT' )
        yield
      rescue Interrupt
        note_interrupt
      rescue StandardError, ScriptError => e
        @engine.handle_exception e
      ensure
        @in_gloo = false
        trap( 'INT' ) { note_interrupt }
      end
    end

    #
    # Do the block in a moment, once what wx and gloo are doing now has
    # finished. In place of wxRuby's call_after (wxruby3 2.0.0): its event can be
    # looked at by Ruby's garbage collector after wx has freed it, which
    # crashes the app now and then.
    #
    def later( &block )
      @later << block
      start_later
    end

    #
    # Draw what's waiting to be drawn, now, rather than when the script
    # that's running has finished. The person can't use any window but
    # this one meanwhile, and nothing else that waits for the script
    # (message boxes, on_shown, timers) runs early.
    #
    def draw_now( frame )
      app = ::Wx.get_app
      @drawing = true
      app.suspend_processing_of_pending_events
      app.safe_yield( frame, true )
    ensure
      app.resume_processing_of_pending_events
      @drawing = false
      start_later
    end

    private

    #
    # A beat every HEARTBEAT_MS: the app's beat (timers, queued work, the
    # debugging prompt), or, after Ctrl-C or stop_loop, the end of the
    # loop: the app closes its windows, then the loop ends. (Asked
    # before wx's loop has begun, eg. from on_start, an exit would be
    # ignored; the beat comes once it runs.)
    #
    def start_heartbeat
      wx_app = ::Wx.get_app
      @heartbeat = ::Wx::Timer.new( wx_app, HEARTBEAT_TIMER_ID )
      wx_app.evt_timer( HEARTBEAT_TIMER_ID ) { heartbeat }
      @heartbeat.start( HEARTBEAT_MS )
    end

    #
    # Set up the timer that runs what's to be done later.
    #
    def make_later_timer
      wx_app = ::Wx.get_app
      @later_timer = ::Wx::Timer.new( wx_app, LATER_TIMER_ID )
      wx_app.evt_timer( LATER_TIMER_ID ) { run_later }
    end

    #
    # Start the wait, if there's anything to do.
    #
    def start_later
      @later_timer.start( LATER_MS, true ) if @later.any? && @running
    end

    #
    # Do what was to be done later, in order. Not while a window is being
    # drawn (draw_now starts the wait again). Anything added meanwhile
    # waits its turn. One of them can wait for a person (a message box);
    # the rest are then done from the box's own loop.
    #
    def run_later
      return if @drawing

      @later.size.times { @later.shift&.call }
    ensure
      start_later
    end

    #
    # One beat.
    #
    def heartbeat
      return if @drawing

      return run_gloo { @app.beat } unless @interrupted || @stop_requested
      # A box is open over a window: the loop ends once it's answered.
      return if @boxes&.positive?

      @heartbeat.stop
      run_gloo { @app.loop_ending }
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

  end
end
