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

  KEYWORD = 'desktop'.freeze
  KEYWORD_SHORT = 'desktop'.freeze
  APP_KIND = 'desktop'.freeze
  ON_START = 'on_start'.freeze

  NOT_IN_SCRIPT_MODE_ERR = "Could not start the desktop: an app runs in App mode. Run it with 'gloo --app %s'.".freeze
  ALREADY_RUNNING_ERR = 'Could not start the desktop: it is already running.'.freeze
  LOOP_RAN_ERR = 'Could not start the desktop: its loop has already run in this gloo process, and can run only once. Quit gloo and start it again.'.freeze
  UNAVAILABLE_ERR = 'Could not start the desktop: the toolkit could not be loaded: %s'.freeze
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
    return super + %w[start stop running?]
  end

  #
  # Start the desktop: it becomes the running app (which calls start).
  # Refused, with an error, in Script mode, while it's running, after
  # the loop has run in this process, or when the toolkit can't load.
  #
  def msg_start
    return script_mode_err if @engine.mode == Gloo::App::Mode::SCRIPT
    return @engine.err( ALREADY_RUNNING_ERR ) if running_app?

    backend = DesktopBackend.create( @engine )
    return @engine.err( LOOP_RAN_ERR ) if backend.loop_ran?
    return @engine.err( format( UNAVAILABLE_ERR, backend.unavailable_reason ) ) unless backend.available?

    @backend = backend
    start_as_running_app
  end

  #
  # Stop the desktop: its loop ends. If it's the running app, the
  # interpreter is again.
  #
  def msg_stop
    return end_as_running_app if running_app?

    stop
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
  # then show the debugging prompt, if there is one.
  #
  def loop_started
    run_script ON_START
    @prompt&.show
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
    @prompt&.poll
  end


  private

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
  # (debugging), rather than by the app's start file? Nothing has been
  # typed until the prompt runs.
  #
  def started_from_prompt?
    return !@engine.last_cmd.nil?
  end

  #
  # Is someone at a terminal to type at the debugging prompt?
  #
  def prompt_wanted?
    return @engine.interactive? && !@engine.args.quiet?
  end

  #
  # Run one of the desktop's scripts, if it has it. Ctrl-C stops it
  # the gloo way, and an error is reported, so the loop carries on.
  #
  def run_script( name )
    o = find_child name
    return unless o

    @engine.run_interruptible { Gloo::Exec::Dispatch.message( @engine, 'run', o ) }
  rescue StandardError, ScriptError => e
    @engine.handle_exception e
  end

  #
  # A desktop is an app, and an app runs in App mode. Started from a
  # script run (gloo folder/start.gloo) it's a mistake: report it,
  # with the command that runs the app, instead of starting.
  #
  def script_mode_err
    @engine.err format( NOT_IN_SCRIPT_MODE_ERR, app_folder )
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
                      'Windows, menus and controls are added to it in later releases of gloo-desktop.',
      :children => [
        '{code} (string) — the app\'s code, for its log files and settings. Blank means the name of the app\'s folder.',
        '{name} (string) — the app\'s name, for display. Blank means the code.',
        '{on_start} (script) — run inside the loop as it starts.'
      ],
      :messages => [
        'start — Make the desktop the running app and run its loop: on_start runs, then timers and queued work run as they come due. ' \
          'The loop stays up with no window open, until it is stopped. When it ends, gloo quits (timers, then the app, then on_quit); ' \
          'started from a command typed at the gloo > prompt, it goes back to the prompt instead. ' \
          'While it runs at a terminal, a plain gloo (desktop) > prompt reads commands, for debugging (no editing or history; Ctrl-D closes it). ' \
          'Ctrl-C stops a script that is running; with nothing running, it ends the loop.',
        'stop — End the loop. Safe to send to a desktop that is not running.',
        'running? — Is the desktop running? It is true or false.'
      ],
      :errors => [
        "Could not start the desktop: an app runs in App mode. Run it with 'gloo --app {folder}'. (Started from a script run.)",
        'Could not start the desktop: it is already running.',
        'Could not start the desktop: its loop has already run in this gloo process, and can run only once. Quit gloo and start it again.',
        'Could not start the desktop: the toolkit could not be loaded: {why}. (wxRuby3 is not installed or not set up.)'
      ],
      :notes => 'A desktop is an app, and runs in App mode: gloo --app {folder}, whose start.gloo ends with tell app.desktop to start. ' \
                'The desktop loop can run only once in each gloo process. ' \
                'In Test mode (gloo --test) a fake desktop with no screen is used: start runs on_start and returns with the desktop still running, ' \
                'so a test can go on to check it, and ends with stop.',
      :examples => <<~EXAMPLES.strip
        load lib desktop

        app [can] :
          desktop [desktop] :
            code [string] : hello
            name [string] : Hello
            on_start [script] :
              log 'Hello started' (info)

        tell app.desktop to start
      EXAMPLES
    }
  end

end
