# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A CLI shell.
#

class Shell < Gloo::Core::Obj

  # A shell is an app: started, it's the running app (code, name).
  include Gloo::Core::AppObj

  KEYWORD = 'shell'.freeze
  KEYWORD_SHORT = 'shell'.freeze
  PROMPT = 'prompt'.freeze
  DEFAULT_ACTION = 'default_action'.freeze
  INCLUDE_QUIT = 'include_quit'.freeze
  ON_UNKNOWN_CMD = 'on_unknown_command'.freeze
  ON_EMPTY_CMD = 'on_empty_command'.freeze
  BEFORE_ACTION = 'before_action'.freeze
  AFTER_ACTION = 'after_action'.freeze
  WITH_COMMAND = 'with_command'.freeze
  NOT_IN_SCRIPT_MODE_ERR = "Could not start the shell: an app runs in App mode. Run it with 'gloo --app %s'.".freeze
  UNKNOWN_APP_FOLDER = '<folder>'.freeze
  APP_KIND = 'cli'.freeze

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
  # The kind of app a shell is.
  #
  def app_kind
    return APP_KIND
  end

  #
  # Get the value of the prompt child object.
  # Returns nil if there is none.
  #
  def prompt
    o = find_child PROMPT
    return '' unless o

    return o.value
  end

  # 
  # Get the value of the include_quit child object.
  # Returns false if there is none.
  #
  def include_quit?
    o = find_child INCLUDE_QUIT
    return o.value if o
    return false
  end
  
  
  # ---------------------------------------------------------------------
  #    Children
  # ---------------------------------------------------------------------

  #
  # Does this object have children to add when an object
  # is created in interactive mode?
  # This does not apply during obj load, etc.
  #
  def add_children_on_create?
    return true
  end

  #
  # Add children to this object.
  # This is used by containers to add children needed
  # for default configurations.
  #
  def add_default_children
    fac = @engine.factory
    fac.create_string PROMPT, '> ', self
    fac.create_script DEFAULT_ACTION, '', self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + [ 'start', 'stop' ]
  end

  #
  # Get the shell runner or initialize it if it doesn't exist.
  # In App mode, any CLI parameter(s) after the app path become the
  # runner's single command (see ShellRunner#single_command?) rather
  # than files for gloo to load - @engine.args keeps those out of
  # @engine.args.files for exactly this reason.
  #
  def get_runner
    set_with_command
    return @runner ||= ShellRunner.new( @engine, self, command: @engine.args.command_tokens )
  end

  #
  # If the app was invoked with a supplied command, record it on a
  # with_command child (creating it if the script hasn't declared one
  # itself), so scripts can tell a one-shot run from an interactive
  # session - even before the shell starts (e.g. to skip a banner or
  # menu). Left untouched (and uncreated) when no command was given.
  #
  def set_with_command
    tokens = @engine.args.command_tokens
    return if tokens.empty?

    o = find_child( WITH_COMMAND ) || @engine.factory.create_string( WITH_COMMAND, '', self )
    o.set_value( tokens.join( ' ' ) )
  end

  #
  # Start the shell: it becomes the running app (which calls start).
  # If the app was invoked with extra command-line arguments, execute
  # that one command and return. Otherwise, enter the interactive REPL.
  #
  def msg_start
    return script_mode_err if @engine.mode == Gloo::App::Mode::SCRIPT

    get_runner

    # add_test_commands
    add_quit_command

    start_as_running_app
  end

  #
  # Called by the running app: run the shell until it ends. Then the
  # interpreter is the running app again.
  #
  def start
    get_runner.start
  ensure
    end_as_running_app
  end

  #
  # Called by the running app when it stops: end the shell's loop.
  #
  def stop
    @runner&.stop
  end

  #
  # A shell is an app, and an app runs in App mode. Started from a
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

  #
  # Stop the shell. If it's the running app, the interpreter is again.
  #
  def msg_stop
    return end_as_running_app if running_app?

    stop
  end

  #
  # Add a command to the shell.
  #
  def add_command obj, command_data
    runner = get_runner
    runner.add_command_node( command_data )
  end

  
  # ---------------------------------------------------------------------
  #    Context
  # ---------------------------------------------------------------------

  def set_context key, value
    @runner.set_context( key, value )
  end

  #
  # Run the on_unknown_cmd script if one exists.
  # Returns true if the script was found and run, false otherwise.
  #
  def run_on_unknown_cmd
    o = find_child ON_UNKNOWN_CMD
    return false unless o

    Gloo::Exec::Dispatch.message( @engine, 'run', o )
    return true
  end

  #
  # Run the on_empty_command script if one exists.
  # Returns true if the script was found and run, false otherwise.
  #
  def run_on_empty_cmd
    o = find_child ON_EMPTY_CMD
    return false unless o

    Gloo::Exec::Dispatch.message( @engine, 'run', o )
    return true
  end

  #
  # Run the before_action script if one exists.
  #
  def run_before_action
    o = find_child BEFORE_ACTION
    return unless o

    Gloo::Exec::Dispatch.message( @engine, 'run', o )
  end

  #
  # Run the after_action script if one exists.
  #
  def run_after_action
    o = find_child AFTER_ACTION
    return unless o

    Gloo::Exec::Dispatch.message( @engine, 'run', o )
  end


  # ---------------------------------------------------------------------
  #    Commands
  # ---------------------------------------------------------------------

  #
  # Quit the shell.
  #
  def add_quit_command
    return unless include_quit?

    @runner.add_command_node({
      name: "quit",
      description: "Quit the application",
      method: "cmd_quit"
    })
  end

  # ---------------------------------------------------------------------
  #    Object Documentation
  # ---------------------------------------------------------------------

  #
  # Get the object's documentation data.
  #
  def self.doc_data
    {
      :name => KEYWORD,
      :shortcut => KEYWORD_SHORT,
      :description => 'A CLI shell — an interactive command-driven ' \
        'REPL, or a one-shot command executor when the app is invoked ' \
        'with extra command-line arguments. Build up the command tree ' \
        'by adding command objects (see the command object type) that ' \
        'register themselves with this shell.',
      :children => [
        'code (string) — Optional. The app\'s code, for its log files and settings. Blank means the name of the app\'s folder (gloo --app {folder}).',
        'name (string) — Optional. The app\'s name, for display. Blank means the code.',
        "prompt (string) — Default: '> '. The prompt shown at each turn of the REPL.",
        'default_action (script) — Run when the user presses RETURN with no input.',
        'include_quit (boolean) — Optional. If true, a built-in quit command is added automatically.',
        'on_error (script) — Optional. An ordinary on_error event script: like any on_error, it runs when an error is reported anywhere, including in a command. (A Ruby exception in a command is logged and runs on_exception; the shell carries on.)',
        "on_unknown_command (script) — Optional. Run when the input doesn't match any known command; if absent, a default \"Unknown command\" message is shown instead.",
        'on_empty_command (script) — Optional. Run when the user submits an empty line.',
        'before_action (script) — Optional. Run before every command executes.',
        'after_action (script) — Optional. Run after every command executes.',
        'with_command (string) — Not present by default. Set (and created if the ' \
          'script hasn\'t declared it) to the supplied command text whenever the app ' \
          'was invoked with extra command-line arguments - check for it to tell a ' \
          'one-shot run from an interactive session.'
      ],
      :messages => [
        'start — Start the shell. If the app was invoked with extra command-line arguments, execute that one command and return; otherwise enter the interactive REPL. ' \
          'A shell is an app and runs in App mode (gloo --app {folder}): started from a script run (gloo {folder}/start.gloo) it does not start, and reports ' \
          "Could not start the shell: an app runs in App mode. Run it with 'gloo --app {folder}'.",
        'stop — Stop a running shell.'
      ],
      :notes => 'No vault documentation exists for this object type — ' \
        'this was authored directly from the code. Commands attach to ' \
        'a shell either by declaring a command object as a child and ' \
        'sending it the register message with this shell\'s path, or ' \
        'by calling add_command directly. The underlying tree/REPL ' \
        'engine here was later ported into dev/gloo itself (as ' \
        'Gloo::Shell::Runner) to power the interactive help shell. ' \
        'Ctrl-C during a command stops it and comes back to the ' \
        'shell\'s prompt; at an empty prompt it says how to leave ' \
        '(with include_quit). See doc application, Stopping with Ctrl-C. ' \
        'Started, a shell is the running app (gloo 7.5): timers go off ' \
        'while it waits at its prompt, with their output above it and ' \
        'what was typed kept.'
    }
  end

end
