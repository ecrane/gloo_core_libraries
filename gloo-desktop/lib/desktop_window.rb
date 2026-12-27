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
#   on_shown    once it's on screen: start something slow. (Or open a
#               window, such as Loading…, from a slow script: it's drawn
#               at once.)
#   on_closing  closing, but still there, data and all: save here.
#   on_closed   gone.
# The closing pair runs for every way it closes: its close button,
# `tell hello to close`, and the desktop stopping.
#

class DesktopWindow < Gloo::Core::Obj

  include DesktopBinding
  include DesktopScript
  include DesktopErrors

  KEYWORD = 'window'.freeze
  KEYWORD_SHORT = 'win'.freeze
  TITLE = 'title'.freeze
  BIND_TITLE = 'bind_title'.freeze
  BOUND_TITLE = 'bound_title'.freeze
  WIDTH = 'width'.freeze
  HEIGHT = 'height'.freeze
  RESIZABLE = 'resizable'.freeze
  REMEMBER_POSITION = 'remember_position'.freeze
  CONTENT = 'content'.freeze
  ON_OPEN = 'on_open'.freeze
  ON_SHOWN = 'on_shown'.freeze
  ON_CLOSING = 'on_closing'.freeze
  ON_CLOSED = 'on_closed'.freeze

  DEFAULT_WIDTH = 400
  DEFAULT_HEIGHT = 300

  NOT_RUNNING_ERR = "Could not open %s: the desktop isn't running (tell app.desktop to start).".freeze
  DOCUMENT_ERR = 'Could not open %s: open its document instead (tell %s to open).'.freeze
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
  # an alias to another object, which it then follows (DesktopBindings);
  # in a document, bind_title points bound_title at its data.
  #
  def followed_settings
    return [ TITLE, BOUND_TITLE ]
  end

  #
  # A setting changed while the window is open (its own, or what it
  # points to): the title shows at once.
  #
  def setting_changed( name )
    return unless @view && followed_settings.include?( name )

    @view.update( title: title_value )
  end


  # ---------------------------------------------------------------------
  #    Settings
  # ---------------------------------------------------------------------

  #
  # The title: in a document, what bind_title names, unless that's blank;
  # then the title child, or the window's name.
  #
  def title_value
    bound = find_child_value( BOUND_TITLE ).to_s
    return bound unless bound.strip.empty?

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

  #
  # Does the window open where it was left? Yes, unless
  # remember_position is false.
  #
  def remember_position?
    return find_child_value( REMEMBER_POSITION ) != false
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
    fac.create_bool REMEMBER_POSITION, true, self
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

    return failed( format( DOCUMENT_ERR, pn, document.pn ) ) if document && !document.copy?

    desktop = DesktopApp.running( @engine )
    return failed( format( NOT_RUNNING_ERR, pn ) ) unless desktop

    run_desktop_script ON_OPEN
    # on_open may have opened it already (eg. tell ^ to open).
    return if open?

    prepare
    build( desktop )
    desktop.window_opened( self )
    document&.remember_saved
    @view.show
  end

  #
  # Close the window. Nothing if it's closed. A changed document asks
  # first; not with force.
  #
  def close_window( force: false )
    return unless open?

    @force_close = force
    @view.close
  ensure
    @force_close = false
  end

  #
  # Called by the view before it closes: can it? A changed document asks
  # whether to save, and closes later (DesktopSaving).
  #
  def may_close?
    return true if @force_close || document.nil?

    return document.may_close?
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
  # what was being typed is finished, on_closing runs, and where the
  # window is, is remembered.
  #
  def view_closing
    finish_entries
    run_desktop_script ON_CLOSING
    remember_place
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
    document&.window_closed
  end


  #
  # The document this is the window of, or nil.
  #
  def document
    return parent.is_a?( DesktopDocument ) ? parent : nil
  end


  private

  #
  # The path its place is kept by. Every copy of a document's window has
  # the same: the one in the document as declared.
  #
  def place_path
    return document ? "#{document.definition.pn}.#{name}" : pn
  end

  #
  # After on_open, before anything is built: in a document, the title
  # and the controls are bound to its data, and the controls make and set
  # what others may bind to (a table's shown_count), so a binding from
  # anywhere in the window finds it.
  #
  def prepare
    point_at_data( BIND_TITLE, BOUND_TITLE )
    content = find_child( CONTENT )
    return unless content.is_a?( DesktopPanel )

    content.bind_to_data
    content.prepare
  end

  #
  # The size the window asks for: its width and height.
  #
  def own_size
    return { width: size_value( WIDTH, DEFAULT_WIDTH ), height: size_value( HEIGHT, DEFAULT_HEIGHT ) }
  end

  #
  # Where the window goes: its size, and its position (x and y), nil to
  # centre it. That's where it was left, if it's remembered; one that
  # can't be resized always has the size it asks for. A document's has the
  # size the last one closed had, and its own position
  # (DesktopDocument#next_position).
  #
  def placement( desktop )
    size = own_size
    place = desktop.places.find( place_path, desktop.backend.displays ) if remember_position?
    size = place.slice( :width, :height ) if place && resizable?
    return size.merge( position: document.definition.next_position( size, desktop.backend.displays ) ) if document
    return size.merge( position: nil ) unless place

    return size.merge( position: [ place[ :x ], place[ :y ] ] )
  end

  #
  # Remember where the window is, for the next time it opens. Not while
  # it fills the screen (the view gives no place): it keeps the last one.
  #
  def remember_place
    return unless remember_position? && open?

    place = @view.place
    @desktop&.places&.remember( place_path, place ) if place
  end

  #
  # Make the window's view and its controls, from content.
  #
  def build( desktop )
    @desktop = desktop
    @view = desktop.backend.open_window( self, title: title_value, resizable: resizable?, own_size: own_size, **placement( desktop ) )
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
        '{bind_title} (string) — in a document: the name of the data its title follows. While that is blank, title is shown.',
        "{width} (integer) — the width in pixels. Missing or 0 means #{DEFAULT_WIDTH}.",
        "{height} (integer) — the height in pixels. Missing or 0 means #{DEFAULT_HEIGHT}.",
        '{resizable} (boolean) — can it be resized? Missing means true.',
        '{remember_position} (boolean) — does it open where it was left, with the size it had? Missing means true. False always opens it centred, with its width and height.',
        '{content} (panel) — the window\'s controls.',
        '{on_open} (script) — run before the window appears: fill it in, so it shows up complete. Only when it really opens, not when an open window is brought to the front.',
        '{on_shown} (script) — run once the window is on screen: start something slow.',
        '{on_closing} (script) — run as the window closes, while it is still there: save here.',
        '{on_closed} (script) — run once the window is gone.'
      ],
      :messages => [
        'open — Open the window: on_open runs, it appears (at once, even if the script goes on to something slow), then on_shown runs. If it is open, it comes to the front instead.',
        'close — Close the window, as its close button does: on_closing, then on_closed. Nothing if it is closed.',
        'open? — Is the window open? It is true or false.'
      ],
      :errors => [
        "Could not open {window}: open its document instead (tell {document} to open).",
        "Could not open {window}: the desktop isn't running (tell app.desktop to start)."
      ],
      :notes => 'on_closing and on_closed run for every way a window closes: its close button, close, and the desktop stopping. ' \
                'When the last window closes, the desktop\'s on_last_window runs (not when the desktop is stopping). ' \
                'While the window is open, a change to its title shows at once; width, height and resizable are read when it opens. ' \
                'The first time, a window opens centred. After that it opens with the position and size it had when it last closed ' \
                '(quitting closes every window), rather than its width and height; one that can\'t be resized has just its position remembered. ' \
                'If that\'s no longer on a screen, it is moved onto one. ' \
                'It can\'t be made smaller than its controls need, or than its own width and height if they are less. ' \
                'Positions are kept by the window\'s path in {code}.windows.gloo, in gloo\'s config folder; delete the file to forget them. ' \
                'In Test mode the file is in gloo\'s tmp folder instead. ' \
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
