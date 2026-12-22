# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A desktop window: [window]. `tell hello to open` opens it (the
# desktop must be running); opening it again brings it to the front.
# Its controls are in its content [panel].
#
# Its events (Design Q8):
#   on_open     before it appears: fill it in, so it shows up complete.
#               Only when it really opens, not when it's brought to the
#               front.
#   on_shown    once it's on screen: start something slow.
#   on_closing  closing, but still there, data and all: save here.
#   on_closed   gone.
# The closing pair runs for every way it closes: its close button,
# `tell hello to close`, and the desktop stopping.
#

class DesktopWindow < Gloo::Core::Obj

  include DesktopScript
  include DesktopErrors

  KEYWORD = 'window'.freeze
  KEYWORD_SHORT = 'win'.freeze
  TITLE = 'title'.freeze
  WIDTH = 'width'.freeze
  HEIGHT = 'height'.freeze
  RESIZABLE = 'resizable'.freeze
  CONTENT = 'content'.freeze
  ON_OPEN = 'on_open'.freeze
  ON_SHOWN = 'on_shown'.freeze
  ON_CLOSING = 'on_closing'.freeze
  ON_CLOSED = 'on_closed'.freeze

  DEFAULT_WIDTH = 400
  DEFAULT_HEIGHT = 300

  NOT_RUNNING_ERR = "Could not open %s: the desktop isn't running (tell app.desktop to start).".freeze
  NOT_A_PANEL_WARN = '%s: content is not a panel, so the window is empty.'.freeze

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
  # Is the window open?
  #
  def open?
    return @view ? @view.open? : false
  end

  #
  # The window's view in the backend, while it's open.
  #
  attr_reader :view

  #
  # The controls built for the window while it's open.
  #
  def controls
    return @controls || []
  end

  #
  # The window's default button, the one Enter clicks, or nil. With more
  # than one, the last (as wx does).
  #
  def default_button
    return controls.reverse.find { |c| c.is_a?( DesktopButton ) && c.default? }
  end

  #
  # Finish what's been typed in the window's input controls: warn about
  # what doesn't suit its value, and show the value (DesktopInput).
  #
  def finish_entries
    controls.each { |c| c.finish_entry if c.is_a?( DesktopInput ) }
  end

  #
  # The settings the window follows while it's open. Its title can be
  # an alias to another object, which it then follows (DesktopBindings).
  #
  def followed_settings
    return [ TITLE ]
  end

  #
  # A setting changed while the window is open (its own, or what it
  # points to): the title shows at once.
  #
  def setting_changed( name )
    return unless @view && name == TITLE

    @view.update( title: title_value )
  end


  # ---------------------------------------------------------------------
  #    Settings
  # ---------------------------------------------------------------------

  #
  # The title: the title child, or the window's name.
  #
  def title_value
    title = find_child_value( TITLE ).to_s
    return title.empty? ? name : title
  end

  #
  # A size: the child's value, or the default if it's missing or not
  # more than 0.
  #
  def size_value( child, default )
    size = find_child_value( child ).to_i
    return size.positive? ? size : default
  end

  #
  # Can the window be resized? Yes, unless resizable is false.
  #
  def resizable?
    return find_child_value( RESIZABLE ) != false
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
  # Add the default children: the settings, and an empty content panel.
  #
  def add_default_children
    fac = @engine.factory
    fac.create_string TITLE, '', self
    fac.create_int WIDTH, DEFAULT_WIDTH, self
    fac.create_int HEIGHT, DEFAULT_HEIGHT, self
    fac.create_bool RESIZABLE, true, self
    content = fac.create_new( CONTENT, '', DesktopPanel, self )
    content.add_default_children
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + %w[open close open?]
  end

  #
  # Open the window, or bring it to the front if it's open.
  #
  def msg_open
    open_window
  end

  #
  # Close the window, as its close button does. Nothing if it's closed.
  #
  def msg_close
    close_window
  end

  #
  # Is the window open? It is true or false.
  #
  def msg_open?
    return @engine.heap.it.set_to( open? )
  end


  # ---------------------------------------------------------------------
  #    Opening and closing
  # ---------------------------------------------------------------------

  #
  # Open the window: on_open runs, then it's built and shown. Already
  # open, it comes to the front instead. An error if the desktop isn't
  # running.
  #
  def open_window
    return @view.to_front if open?

    desktop = DesktopApp.running( @engine )
    return failed( format( NOT_RUNNING_ERR, pn ) ) unless desktop

    run_desktop_script ON_OPEN
    # on_open may have opened it already (eg. tell ^ to open).
    return if open?

    prepare
    build( desktop )
    desktop.window_opened( self )
    @view.show
  end

  #
  # Close the window. Nothing if it's closed.
  #
  def close_window
    @view.close if open?
  end

  #
  # Called by the view once the window is on screen.
  #
  def view_shown
    run_desktop_script ON_SHOWN
  end

  #
  # Called by the view when the window comes to the front: the desktop's
  # front_window points to it.
  #
  def view_activated
    @desktop&.window_activated( self )
  end

  #
  # Called by the view as the window closes, while it's still there:
  # what was being typed is finished, and on_closing runs.
  #
  def view_closing
    finish_entries
    run_desktop_script ON_CLOSING
  end

  #
  # Called by the view once the window is gone: its controls forget
  # their views, on_closed runs, and the desktop hears it closed (which
  # may run on_last_window).
  #
  def view_closed
    @view = nil
    closed_controls = controls
    closed_controls.each( &:forget_view )
    @controls = nil
    run_desktop_script ON_CLOSED
    @desktop&.window_closed( self, closed_controls )
    @desktop = nil
  end


  private

  #
  # After on_open, before anything is built: the controls make and set
  # what others may bind to (a table's shown_count), so a binding from
  # anywhere in the window finds it.
  #
  def prepare
    content = find_child( CONTENT )
    content.prepare if content.is_a?( DesktopPanel )
  end

  #
  # Make the window's view and its controls, from content.
  #
  def build( desktop )
    @desktop = desktop
    @view = desktop.backend.open_window( self,
                                         title: title_value,
                                         width: size_value( WIDTH, DEFAULT_WIDTH ),
                                         height: size_value( HEIGHT, DEFAULT_HEIGHT ),
                                         resizable: resizable? )
    @controls = []
    content = find_child( CONTENT )
    return unless content
    return @engine.warn( format( NOT_A_PANEL_WARN, pn ) ) unless content.is_a?( DesktopPanel )

    content.build_view( @view, nil, @controls )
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
      :description => 'A desktop window. Opened while the desktop is running, it shows the controls in its content panel. ' \
                      'Opening a window that is already open brings it to the front.',
      :children => [
        '{title} (string) — the title. Blank means the window\'s name.',
        "{width} (integer) — the width in pixels. Missing or 0 means #{DEFAULT_WIDTH}.",
        "{height} (integer) — the height in pixels. Missing or 0 means #{DEFAULT_HEIGHT}.",
        '{resizable} (boolean) — can it be resized? Missing means true.',
        '{content} (panel) — the window\'s controls.',
        '{on_open} (script) — run before the window appears: fill it in, so it shows up complete. Only when it really opens, not when an open window is brought to the front.',
        '{on_shown} (script) — run once the window is on screen: start something slow.',
        '{on_closing} (script) — run as the window closes, while it is still there: save here.',
        '{on_closed} (script) — run once the window is gone.'
      ],
      :messages => [
        'open — Open the window: on_open runs, it appears, then on_shown runs. If it is open, it comes to the front instead.',
        'close — Close the window, as its close button does: on_closing, then on_closed. Nothing if it is closed.',
        'open? — Is the window open? It is true or false.'
      ],
      :errors => [
        "Could not open {window}: the desktop isn't running (tell app.desktop to start)."
      ],
      :notes => 'on_closing and on_closed run for every way a window closes: its close button, close, and the desktop stopping. ' \
                'When the last window closes, the desktop\'s on_last_window runs (not when the desktop is stopping). ' \
                'While the window is open, a change to its title shows at once; width, height and resizable are read when it opens. ' \
                'The title, and any setting a control follows (a label\'s text, a button\'s enabled, visible), can be an alias to another object: ' \
                'it shows that object\'s value and follows it while the window is open. One whose object is not found shows blank, with a warning.',
      :examples => <<~EXAMPLES.strip
        hello [window] :
          title [string] : Hello
          width [int] : 300
          height [int] : 150
          content [panel] :
            elements [can] :
              greeting [label] :
                text [string] : Hello from gloo
              greet [button] :
                label [string] : Say hello
                on_click [script] :
                  show 'hello'
      EXAMPLES
    }
  end

end
