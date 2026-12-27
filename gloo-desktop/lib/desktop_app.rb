# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A desktop app: [desktop]. Started (`tell app.desktop to start`, in
# App mode), it becomes the running app and runs the desktop's loop,
# with gloo inside it: on_start when the loop starts, then a heartbeat
# that runs timers, queued work and the debugging prompt. The loop
# stays up with no window open, until it's stopped.
#
# When the loop ends, gloo quits (timers, then the app, then on_quit).
# Started from a command typed at the gloo > prompt, it goes back to
# the prompt instead.
#
# The desktop never calls the toolkit itself: it goes through the
# desktop backend (DesktopBackend), wx or fake.
#

class DesktopApp < Gloo::Core::Obj

  # A desktop is an app: started, it's the running app (code, name).
  include Gloo::Core::AppObj
  include DesktopScript
  include DesktopErrors

  KEYWORD = 'desktop'.freeze
  KEYWORD_SHORT = 'desktop'.freeze
  APP_KIND = 'desktop'.freeze
  ON_START = 'on_start'.freeze
  FIRST_WINDOW = 'first_window'.freeze
  ON_LAST_WINDOW = 'on_last_window'.freeze
  ON_ABOUT = 'on_about'.freeze
  MENU_BAR = 'menu_bar'.freeze
  FRONT_WINDOW = 'front_window'.freeze

  NOT_IN_SCRIPT_MODE_ERR = "Could not start the desktop: an app runs in App mode. Run it with 'gloo --app %s'.".freeze
  ALREADY_RUNNING_ERR = 'Could not start the desktop: it is already running.'.freeze
  LOOP_RAN_ERR = 'Could not start the desktop: its loop has already run in this gloo process, and can run only once. Quit gloo and start it again.'.freeze
  UNAVAILABLE_ERR = 'Could not start the desktop: the toolkit could not be loaded: %s'.freeze
  CANNOT_ANSWER_ERR = "Could not answer '%s': no question with that button is open.".freeze
  NOT_A_WINDOW_ERR = "Could not open the first window: '%s' is not a window.".freeze
  NOT_A_MENU_BAR_WARN = "%s: '%s' is not a menu bar; only the standard menus are shown.".freeze
  CHANGES_LOST_WARN = 'Unsaved changes to %s were lost.'.freeze
  UNKNOWN_APP_FOLDER = '<folder>'.freeze

  #
  # The name of the object type.
  #
  def self.typename
    return KEYWORD
  end

  #
  # The short name of the object type.
  #
  def self.short_typename
    return KEYWORD_SHORT
  end

  #
  # The kind of app a desktop is.
  #
  def app_kind
    return APP_KIND
  end

  #
  # The desktop that's running, its loop up, or nil.
  #
  def self.running( engine )
    app = engine.running_app.obj
    return nil unless app.is_a?( DesktopApp ) && app.loop_running?

    return app
  end

  #
  # The backend the desktop runs on, once started.
  #
  attr_reader :backend

  #
  # Is the desktop's loop running?
  #
  def loop_running?
    return @backend ? @backend.running? : false
  end

  #
  # The windows open now, oldest first.
  #
  def open_windows
    return @windows ||= []
  end

  #
  # The windows and controls on screen now, which follow their own
  # settings (by identity).
  #
  def live
    return @live ||= {}.compare_by_identity
  end

  #
  # The menu bar and the menus and items on it, which follow their own
  # settings while the desktop runs (by identity).
  #
  def menu_parts
    return @menu_parts ||= {}.compare_by_identity
  end

  #
  # The settings followed through an alias (DesktopBindings).
  #
  def bindings
    return @bindings ||= DesktopBindings.new( @engine )
  end

  #
  # Where the app's windows were left (DesktopPlaces).
  #
  def places
    return @places ||= DesktopPlaces.new( @engine, app_code )
  end

  #
  # The window in front, or nil.
  #
  def front_window
    return nil unless find_child( FRONT_WINDOW )

    window = find_child_resolve_alias( FRONT_WINDOW )
    return window.is_a?( DesktopWindow ) ? window : nil
  end


  # ---------------------------------------------------------------------
  #    Children
  # ---------------------------------------------------------------------

  #
  # Does this object have children to add when it's created
  # (with create, not when a file is loaded)?
  #
  def add_children_on_create?
    return true
  end

  #
  # Add the default children.
  #
  def add_default_children
    fac = @engine.factory
    fac.create_string CODE, '', self
    fac.create_string NAME, '', self
    fac.create_script ON_START, '', self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + %w[start stop running? answer]
  end

  #
  # Start the desktop: it becomes the running app (which calls start).
  # Refused, with an error, in Script mode, while it's running, after
  # the loop has run in this process, or when the toolkit can't load.
  #
  def msg_start
    return script_mode_err if @engine.mode == Gloo::App::Mode::SCRIPT
    return failed( ALREADY_RUNNING_ERR ) if running_app?

    backend = DesktopBackend.create( @engine )
    return failed( LOOP_RAN_ERR ) if backend.loop_ran?
    return failed( format( UNAVAILABLE_ERR, backend.unavailable_reason ) ) unless backend.available?

    @backend = backend
    start_as_running_app
  end

  #
  # Stop the desktop: its loop ends. If it's the running app, the
  # interpreter is again. A document with unsaved changes is asked about
  # first, and Cancel stops the stop.
  #
  def msg_stop
    review_changes { stop_now }
  end

  #
  # Answer the question on screen (Save changes?), by its button, as a
  # person would. For tests: only on the fake backend.
  #
  def msg_answer
    return unless params_given?( 1 )

    text, ok = param_value( 0 )
    return unless ok

    failed( format( CANNOT_ANSWER_ERR, text ) ) unless @backend.respond_to?( :answer ) && @backend.answer( text.to_s )
  end

  #
  # Is the desktop running? It is true or false.
  #
  def msg_running?
    return @engine.heap.it.set_to( running_app? )
  end


  # ---------------------------------------------------------------------
  #    The running app
  # ---------------------------------------------------------------------

  #
  # Called by the running app: run the loop. A loop that blocks (wx)
  # runs until it's stopped, then gloo quits, or goes back to the
  # prompt it was started from. One that doesn't (the fake one) returns
  # with the desktop still running.
  #
  def start
    return @backend.run_loop( self ) unless @backend.blocks?

    run_blocking_loop
  end

  #
  # Called by the running app when it stops: end the loop. Safe to call
  # twice, and after the loop has ended.
  #
  def stop
    @backend&.stop_loop
  end

  #
  # Called by the backend inside the loop as it starts: run on_start,
  # open the first window, then show the debugging prompt, if there is
  # one.
  #
  def loop_started
    @windows = []
    @live = nil
    @bindings = nil
    @places = nil
    places
    @stopping = false
    @discarded = nil
    point_front_window_at nil
    run_desktop_script ON_START
    refresh_menus
    open_first_window
    @prompt&.show
  end

  #
  # Called by the backend inside the loop as it ends (stop, Ctrl-C):
  # close each open window the normal way, so its on_closing and
  # on_closed run. Not on_last_window: the app is already stopping. It's
  # too late to ask about unsaved changes: any not asked about (quit,
  # Ctrl-C) are lost, with a warning.
  #
  def loop_ending
    @stopping = true
    ( unsaved_documents - discarded ).each { |d| @engine.warn format( CHANGES_LOST_WARN, d.display_name ) }
    open_windows.dup.each { |w| w.close_window( force: true ) }
  end

  #
  # A window has opened: it's in front, and it and its controls follow
  # their settings, and what their aliases point to.
  #
  def window_opened( window )
    open_windows << window
    point_front_window_at window
    live[ window ] = true
    # The app's first document, loaded since the menus were made.
    refresh_menus if window.document && !@save_items && menus_can_save?
    window.controls.each { |c| live[ c ] = true }
    bindings.window_opened( window )
  end

  #
  # A window has closed. After the last one, on_last_window runs,
  # unless the app is stopping.
  #
  def window_closed( window, controls = [] )
    open_windows.delete( window )
    live.delete( window )
    controls.each { |c| live.delete( c ) }
    bindings.window_closed( window )
    refresh_save_items
    point_front_window_at open_windows.last if front_window.equal?( window ) || open_windows.empty?
    run_desktop_script ON_LAST_WINDOW if open_windows.empty? && !@stopping
  end

  #
  # Called by the running app whenever an object's value changes. If
  # it's a setting of a window or control that's on screen (a label's
  # text, an image's path), that one updates at once; so does one that
  # follows it through an alias (DesktopBindings). Anything else,
  # including an object with no parent yet, is ignored.
  #
  def value_changed( obj )
    owner = obj.parent
    owner.setting_changed( obj.name ) if owner && ( live.key?( owner ) || menu_parts.key?( owner ) )
    setting_in_group_changed( obj )
    bindings.value_changed( obj )
    document_changed( obj )
  end

  #
  # If the object is in an open document's data, show whether that has
  # unsaved changes now.
  #
  def document_changed( obj )
    return if open_documents.empty?

    o = obj
    o = o.parent while o && !o.is_a?( DesktopDocument )
    o.show_changed if o&.open_document?
  end

  #
  # A setting in a group of settings changed (a table's filter.criteria):
  # the group is a plain container, so its control, one level up, hears
  # it by its dotted name.
  #
  def setting_in_group_changed( obj )
    group = obj.parent
    control = group&.parent
    return unless control && live.key?( control )
    return if live.key?( group )

    control.setting_changed( "#{group.name}.#{obj.name}" )
  end

  #
  # A window has come to the front: front_window points to it.
  #
  def window_activated( window )
    point_front_window_at window if open_windows.include?( window )
    refresh_save_items
  end


  # ---------------------------------------------------------------------
  #    Documents
  # ---------------------------------------------------------------------

  #
  # The documents open now, oldest first.
  #
  def open_documents
    return open_windows.filter_map( &:document )
  end

  #
  # The open documents with changes that would be lost.
  #
  def unsaved_documents
    return open_documents.select( &:unsaved? )
  end

  #
  # The document in front, or nil.
  #
  def front_document
    document = front_window&.document
    return document&.open_document? ? document : nil
  end

  #
  # Ask about each document with unsaved changes, one at a time, its
  # window in front. The block runs once all are saved, or not wanted;
  # not if one is cancelled, or couldn't be saved. No window closes
  # before then.
  #
  def review_changes( dropped = [], &block )
    open_documents.each { |d| d.window.finish_entries }
    document = ( unsaved_documents - dropped ).first
    unless document && loop_running?
      @discarded = dropped
      return block.call
    end

    document.window.view.to_front
    document.ask_to_save do |go_on|
      next unless go_on

      dropped += [ document ] if document.unsaved?
      review_changes( dropped, &block )
    end
  end

  #
  # Called by the backend when Save is chosen: the document in front is
  # saved.
  #
  def save_chosen
    document = front_document
    document.save if document&.unsaved?
  end

  #
  # Called by the backend when Revert is chosen: asks, then puts back the
  # document in front.
  #
  def revert_chosen
    document = front_document
    document.ask_to_revert if document&.changed?
  end

  #
  # Save and Revert can be chosen only when the document in front has
  # changes.
  #
  def refresh_save_items
    return unless @backend&.running?

    document = front_document
    @backend.enable_save( document&.unsaved? == true, document&.changed? == true )
  end


  # ---------------------------------------------------------------------
  #    Menus
  # ---------------------------------------------------------------------

  #
  # Make the menus (again), from the menu bar, and follow the settings
  # of what's on it. With no menu bar, there are the standard menus.
  #
  def refresh_menus
    return unless @backend&.running?

    parts = []
    bar = menu_bar
    spec = bar ? bar.menu_spec( parts ) : standard_menus
    spec[ :app_name ] = app_name
    @save_items = spec[ :save ] &&= document?
    @menu_parts = {}.compare_by_identity
    parts.each { |part| @menu_parts[ part ] = true }
    @backend.set_menus( spec )
    refresh_save_items
  end

  #
  # Does the app have a [document]?
  #
  def document?( obj = @engine.heap.root )
    return true if obj.is_a?( DesktopDocument )

    return obj.children.any? { |child| document?( child ) }
  end

  #
  # Called by the backend when a menu item is chosen: its do runs.
  #
  def menu_chosen( item )
    item.chosen
  end

  #
  # Called by the backend when About is chosen: on_about runs, or
  # without one, a simple About box shows the app's name.
  #
  def about_chosen
    return run_desktop_script( ON_ABOUT ) if find_child( ON_ABOUT )

    @backend.show_about( app_name )
  end

  #
  # Called by the backend when Quit is chosen: the desktop stops (its
  # windows close, then gloo quits).
  #
  def quit_chosen
    msg_stop
  end

  #
  # Called by the backend on each heartbeat: tell the clock to check
  # the time (its own thread runs only when Ruby lets it, so ticks are
  # on time whatever the loop does), run what has come due, and read
  # the debugging prompt.
  #
  def beat
    @engine.clock.check
    @engine.run_queued
    # A change inside a plain container isn't always announced.
    front_document&.show_changed
    @prompt&.poll
  end


  private

  #
  # Stop the desktop, with nothing more to ask.
  #
  def stop_now
    return end_as_running_app if running_app?

    stop
  end

  #
  # The documents whose changes the person chose not to save, as the
  # desktop stops.
  #
  def discarded
    return @discarded || []
  end

  #
  # Are Save and Revert switched on for the menus?
  #
  def menus_can_save?
    bar = menu_bar
    return bar.nil? || bar.include?( DesktopMenuBar::INCLUDE_SAVE )
  end

  #
  # Run the loop until it ends. Then the desktop is no longer the
  # running app, and gloo quits: the engine's run ends, through its one
  # quit path. Started from the prompt, it returns to it instead.
  # After Ctrl-C, the Interrupt goes on up, where gloo reports it.
  #
  def run_blocking_loop
    from_prompt = started_from_prompt?
    @prompt = DesktopPrompt.new( @engine ) if prompt_wanted?
    @backend.run_loop( self )
    @engine.stop_running unless from_prompt
  ensure
    @prompt&.close if @prompt&.open?
    @prompt = nil
    end_as_running_app
  end

  #
  # Was the desktop started by a command typed at the gloo > prompt
  # (debugging), rather than by the app's start file? Before gloo 7.9
  # the engine can't say, so it's whether anything has been typed.
  #
  def started_from_prompt?
    return @engine.at_prompt? if @engine.respond_to?( :at_prompt? )

    return !@engine.last_cmd.nil?
  end

  #
  # Is someone at a terminal to type at the debugging prompt?
  #
  def prompt_wanted?
    return @engine.interactive? && !@engine.args.quiet?
  end

  #
  # The menu bar (menu_bar, or what it's an alias to), or nil for none.
  # One that isn't a menu bar warns.
  #
  def menu_bar
    return nil unless find_child( MENU_BAR )

    bar = find_child_resolve_alias( MENU_BAR )
    return bar if bar.is_a?( DesktopMenuBar )

    @engine.warn format( NOT_A_MENU_BAR_WARN, pn, find_child( MENU_BAR ).value )
    return nil
  end

  #
  # The standard menus alone, for a desktop with no menu bar.
  #
  def standard_menus
    return { menus: [], about: true, quit: true, edit_menu: true, window_menu: true, close: true, save: true }
  end

  #
  # Point front_window at the window (nil for none), adding it if it's
  # not there.
  #
  def point_front_window_at( window )
    path = window ? window.pn : ''
    child = find_child( FRONT_WINDOW )
    return @engine.factory.create_alias( FRONT_WINDOW, path, self ) unless child

    child.set_value( path ) unless child.value == path
  end

  #
  # Open the window first_window points to, if there is one.
  #
  def open_first_window
    return unless find_child( FIRST_WINDOW )

    window = find_child_resolve_alias( FIRST_WINDOW )
    unless window.is_a?( DesktopWindow )
      return failed( format( NOT_A_WINDOW_ERR, find_child( FIRST_WINDOW ).value ) )
    end

    window.open_window
  end

  #
  # A desktop is an app, and an app runs in App mode. Started from a
  # script run (gloo folder/start.gloo) it's a mistake: report it,
  # with the command that runs the app, instead of starting.
  #
  def script_mode_err
    failed format( NOT_IN_SCRIPT_MODE_ERR, app_folder )
  end

  #
  # The folder of the file gloo was run with (in Script mode, the
  # first file loaded): the folder to give --app. A placeholder if
  # nothing came from a file.
  #
  def app_folder
    pn = @engine.persist_man.maps.first&.pn
    return pn ? File.dirname( pn ) : UNKNOWN_APP_FOLDER
  end


  # ---------------------------------------------------------------------
  #    Object Documentation
  # ---------------------------------------------------------------------

  public

  #
  # Get the object's documentation data.
  #
  def self.doc_data
    {
      :name => KEYWORD,
      :shortcut => KEYWORD_SHORT,
      :description => 'A desktop app. Started, it becomes the running app and runs the desktop loop, with gloo inside it, until it is stopped. ' \
                      'Its windows are [window] objects; first_window opens when it starts.',
      :children => [
        '{code} (string) — the app\'s code, for its log files, settings and window positions. Blank means the name of the app\'s folder.',
        '{name} (string) — the app\'s name, for display. Blank means the code.',
        '{on_start} (script) — run inside the loop as it starts.',
        '{first_window} (alias) — a window to open when the desktop starts, after on_start.',
        '{on_last_window} (script) — run after the last open window has closed (after its on_closed), unless the desktop is stopping. Without it, the desktop keeps running with no window open.',
        '{menu_bar} (menu_bar, or an alias to one) — the app\'s menu bar: its own menus, plus the standard ones (see the menu_bar object). With none, just the standard menus.',
        '{on_about} (script) — run when About is chosen. Without it, a simple About box shows the app\'s name.',
        '{front_window} (alias) — kept by the desktop, pointing to the window in front (blank with none open), for menu scripts that act on it: tell app.desktop.front_window to close.'
      ],
      :messages => [
        'start — Make the desktop the running app and run its loop: on_start runs, then timers and queued work run as they come due. ' \
          'The loop stays up with no window open, until it is stopped. When it ends, gloo quits (timers, then the app, then on_quit); ' \
          'started from a command typed at the gloo > prompt, it goes back to the prompt instead. ' \
          'While it runs at a terminal, a plain gloo (desktop) > prompt reads commands, for debugging (no editing or history; Ctrl-D closes it). ' \
          'Ctrl-C stops a script that is running; with nothing running, it ends the loop.',
        'stop — End the loop. Each open window closes first, the normal way (on_closing, then on_closed). Safe to send to a desktop that is not running. ' \
          'First, each document with unsaved changes is brought to the front and asked about: Save, Don\'t Save or Cancel. Cancel, or a save that fails, and the desktop carries on. (The quit verb and Ctrl-C don\'t ask: a warning names what was lost.)',
        'answer {button} — In Test mode: answer the question that is open (Save changes?) by the text of its button, as a person would.',
        'running? — Is the desktop running? It is true or false.'
      ],
      :errors => [
        "Could not start the desktop: an app runs in App mode. Run it with 'gloo --app {folder}'. (Started from a script run.)",
        'Could not start the desktop: it is already running.',
        'Could not start the desktop: its loop has already run in this gloo process, and can run only once. Quit gloo and start it again.',
        'Could not start the desktop: the toolkit could not be loaded: {why}. (wxRuby3 is not installed or not set up.)',
        "Could not open the first window: '{first_window}' is not a window.",
        "A warning for a menu_bar that isn't one ({desktop}: '{menu_bar}' is not a menu bar; only the standard menus are shown.)"
      ],
      :notes => 'A desktop is an app, and runs in App mode: gloo --app {folder}, whose start.gloo starts it from on_load (tell app.desktop to start). ' \
                'The desktop loop can run only once in each gloo process. ' \
                'In Test mode (gloo --test) a fake desktop with no screen is used: start runs on_start and returns with the desktop still running, ' \
                'so a test can go on to check it, and ends with stop. ' \
                'Quit, in the menus, stops the desktop the same way as stop.',
      :examples => <<~EXAMPLES.strip
        load lib desktop

        app [can] :
          on_load [script] :
            tell app.desktop to start
          desktop [desktop] :
            code [string] : hello
            name [string] : Hello
            first_window [alias] : hello
            on_start [script] :
              log 'Hello started' as info
            on_last_window [script] :
              tell app.desktop to stop
      EXAMPLES
    }
  end

end
