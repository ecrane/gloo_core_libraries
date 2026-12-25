# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A document: [document]. Its data, and the window that shows it
# (Design Q8, documents). `tell books.book to open path` opens one:
#
#   1. The document as declared (the definition) is copied, with the
#      params filled in (Gloo::Core::Copies): books.book.instances.1.
#   2. on_read runs, in the copy, to fill its data.
#   3. Its window opens. The controls in it bind to the data by name
#      (bind : title is this copy's data.title; DesktopBinding).
#
# Opening the same params again brings that window to the front. When the
# window has closed, the copy goes.
#
# If on_read has an error the window doesn't open: a message box says
# why. A half-read document looks like any other, with blank fields.
#
# The scripts are on_read and on_write, not on_load and on_save: gloo
# runs any script with those names when it loads or saves the file
# they're in.
#

class DesktopDocument < Gloo::Core::Obj

  include DesktopScript
  include DesktopErrors

  KEYWORD = 'document'.freeze
  KEYWORD_SHORT = 'doc'.freeze
  INSTANCES = 'instances'.freeze
  PARAMS = 'params'.freeze
  DATA = 'data'.freeze
  WINDOW = 'window'.freeze
  ON_READ = 'on_read'.freeze

  # How far down and right each new window is from the last.
  CASCADE = 24

  NOT_RUNNING_ERR = DesktopWindow::NOT_RUNNING_ERR
  NO_WINDOW_ERR = 'Could not open %s: it has no window.'.freeze
  TOO_MANY_ERR = 'Could not open %s: it takes %d params, got %d.'.freeze
  NOT_OPEN_ERR = "Could not close %s: it isn't an open document.".freeze
  READ_FAILED_TITLE = 'Could not open %s'.freeze
  SEE_LOG = 'Its on_read script had an error. See the error log.'.freeze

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
  # Is this an open document (a copy), rather than the definition?
  #
  def copy?
    return parent ? parent.holds_copies? : false
  end

  #
  # The document as declared: what this is a copy of, or itself.
  #
  def definition
    return copy? ? parent.parent : self
  end

  #
  # The documents open now: copies of this definition, oldest first.
  #
  def open_copies
    return copies.all
  end

  #
  # The document's window, or nil.
  #
  def window
    win = find_child( WINDOW )
    return win.is_a?( DesktopWindow ) ? win : nil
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
    fac.create_can PARAMS, self
    fac.create_can DATA, self
    fac.create_script ON_READ, '', self
    win = fac.create_new( WINDOW, '', DesktopWindow, self )
    win.add_default_children
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + %w[open close]
  end

  #
  # Open a document with these params (by position), or bring its window
  # to the front if it's open. An open document told to open, with no
  # params, comes to the front itself.
  #
  def msg_open
    values = given_params
    return unless values
    return window&.open_window if copy? && values.empty?

    definition.open_with( values )
  end

  #
  # Close an open document's window, as its close button does.
  #
  def msg_close
    return failed( format( NOT_OPEN_ERR, pn ) ) unless copy?

    window&.close_window
  end


  # ---------------------------------------------------------------------
  #    Opening and closing
  # ---------------------------------------------------------------------

  #
  # Open a copy of this definition with the params, or bring the one
  # that has them to the front.
  #
  def open_with( values )
    problem = reason_not_to_open( values )
    return failed( problem ) if problem

    copy = copies.find( values )
    # One that's still being read has no window yet: it's on its way.
    return copy.window.open? && copy.window.open_window if copy

    copy = copies.make( values )
    return @engine.heap.it.set_to( false ) unless copy
    return unless copy.read_data

    copy.window.open_window
  end

  #
  # Fill the data: on_read runs. False if it had an error (already
  # reported): a message box says why, and the document goes.
  #
  def read_data
    reason = first_error { run_desktop_script ON_READ }
    return true unless reason

    title = format( READ_FAILED_TITLE, definition.name )
    DesktopApp.running( @engine )&.backend&.show_message( title, reason )
    definition.forget( self )
    @engine.heap.it.set_to false
    return false
  end

  #
  # Called by the document's window once it has closed: the document
  # goes (after any script of its own that's still running).
  #
  def window_closed
    definition.forget( self ) if copy?
  end

  #
  # Remove an open document.
  #
  def forget( copy )
    copies.remove( copy )
  end

  #
  # Where a new document's window goes: a little down and right of the
  # last one opened, or nil to centre it (the first). One that would go
  # off the screen starts again at its top left.
  #
  def next_position( size, displays )
    last = open_copies.reverse.filter_map { |c| c.window&.view&.place }.first
    return nil unless last

    area = displays.find { |d| on_display?( last, d ) } || displays.first
    place = { x: last[ :x ] + CASCADE, y: last[ :y ] + CASCADE }
    return [ place[ :x ], place[ :y ] ] if area.nil? || fits?( place.merge( size ), area )

    return [ area[ :x ] + CASCADE, area[ :y ] + CASCADE ]
  end


  private

  #
  # The copies of this definition.
  #
  def copies
    return @copies ||= Gloo::Core::Copies.new( @engine, self, INSTANCES )
  end

  #
  # The values given to open, or nil if one couldn't be worked out
  # (already reported).
  #
  def given_params
    return param_groups.each_index.map do |i|
      value, ok = param_value( i )
      return nil unless ok

      value
    end
  end

  #
  # Why the document can't be opened with these params, or nil.
  #
  def reason_not_to_open( values )
    return format( NOT_RUNNING_ERR, pn ) unless DesktopApp.running( @engine )
    return format( NO_WINDOW_ERR, pn ) unless window

    most = find_child( PARAMS )&.child_count.to_i
    return format( TOO_MANY_ERR, pn, most, values.size ) if values.size > most

    return nil
  end

  #
  # Is the place's top left corner on the display?
  #
  def on_display?( place, display )
    return place[ :x ].between?( display[ :x ], display[ :x ] + display[ :width ] ) &&
           place[ :y ].between?( display[ :y ], display[ :y ] + display[ :height ] )
  end

  #
  # Is all of the place on the display?
  #
  def fits?( place, display )
    return place[ :x ] + place[ :width ] <= display[ :x ] + display[ :width ] &&
           place[ :y ] + place[ :height ] <= display[ :y ] + display[ :height ]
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
      :description => 'A document: data, and the window that shows it. Each open makes its own copy, so several can be open at once, each with its own data.',
      :children => [
        '{params} (container) — what says which document it is: a path, an id. Filled by open, by position.',
        '{data} (container) — the data. The controls in the window bind to it by name.',
        '{on_read} (script) — run as the document opens, before its window: fill data, from wherever it is kept. ^.params and ^.data are this document\'s own.',
        '{window} (window) — the window. Its bind_title names the data its title follows.'
      ],
      :messages => [
        'open {params} — Open a document: a copy is made, the params are filled in, on_read runs, and its window opens. If one is open with the same params, its window comes to the front instead. With every param blank, it is always a new one.',
        'close — Close an open document\'s window, as its close button does. For its own scripts: tell ^[document] to close.'
      ],
      :errors => [
        "Could not open {document}: the desktop isn't running (tell app.desktop to start).",
        'Could not open {document}: it has no window.',
        'Could not open {document}: it takes {n} params, got {n}.',
        "Could not close {document}: it isn't an open document."
      ],
      :notes => 'If on_read has an error, the document doesn\'t open: a message box says why, and it is false. A warning doesn\'t stop it. ' \
                'The open documents are copies, books.book.instances.1 and so on; one goes when its window has closed, and they are never saved with the app\'s files. ' \
                'In a document\'s scripts and aliases, ^ and ^[document] mean the open one they are in; a full path (books.book) means the document as declared, which is what to open. ' \
                'The first window opens centred, each new one a little down and right of the last. All have the size the last one closed had, unless the window\'s remember_position is false. ' \
                'Changes made in the window are not saved.',
      :examples => <<~EXAMPLES.strip
        books [can] :
          book [document] :
            params [can] :
              path [string] :
            data [can] :
              title [string] :
              favorite [bool] :
            on_read [script] :
              put 'The book at ' + ^.params.path into ^.data.title
            window [window] :
              title [string] : Book
              bind_title [string] : title
              content [panel] :
                layout [string] : form
                elements [can] :
                  title [field] :
                    bind [string] : title
                  favorite [checkbox] :
                    bind [string] : favorite

        # From a script, with the desktop running:
        #   tell books.book to open 'emma.md'
      EXAMPLES
    }
  end

end
