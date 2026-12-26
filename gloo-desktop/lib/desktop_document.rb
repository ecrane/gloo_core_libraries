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
# What it does with changes (save, revert, asking) is in DesktopSaving.
#
# The scripts are on_read and on_write, not on_load and on_save: gloo
# runs any script with those names when it loads or saves the file
# they're in.
#

class DesktopDocument < Gloo::Core::Obj

  include DesktopScript
  include DesktopErrors
  include DesktopSaving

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
    return super + %w[open close save revert dirty?]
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
        '{on_validate} (script) — run before a save, to check the data: return what is wrong as text, and nothing is saved. Returning nothing, blank or true means it can be saved.',
        '{on_write} (script) — run to save the document: write data to wherever it is kept. Without it, the document cannot be saved.',
        '{window} (window) — the window. Its bind_title names the data its title follows.'
      ],
      :messages => [
        'open {params} — Open a document: a copy is made, the params are filled in, on_read runs, and its window opens. If one is open with the same params, its window comes to the front instead. With every param blank, it is always a new one.',
        'close — Close an open document\'s window, as its close button does. For its own scripts: tell ^[document] to close.',
        'save — Save an open document: the required inputs are checked, then on_validate runs, then on_write. It is true if it was saved. If not, a message box says why, and it is false.',
        'revert — Put data back as it was last read or saved. The Revert menu item asks first; this does not.',
        'dirty? — Does an open document have unsaved changes? It is true or false.'
      ],
      :errors => [
        "Could not open {document}: the desktop isn't running (tell app.desktop to start).",
        'Could not open {document}: it has no window.',
        'Could not open {document}: it takes {n} params, got {n}.',
        "Could not close {document}: it isn't an open document. (The same for save and revert.)",
        'Could not save {document}: it has no on_write script.'
      ],
      :notes => 'If on_read has an error, the document doesn\'t open: a message box says why, and it is false. A warning doesn\'t stop it. ' \
                'The open documents are copies, books.book.instances.1 and so on; one goes when its window has closed, and they are never saved with the app\'s files. ' \
                'In a document\'s scripts and aliases, ^ and ^[document] mean the open one they are in; a full path (books.book) means the document as declared, which is what to open. ' \
                'The first window opens centred, each new one a little down and right of the last. All have the size the last one closed had, unless the window\'s remember_position is false. ' \
                'data is what gets saved: the document is changed (dirty?) while anything in it differs from what was last read or saved, whoever changed it. Keep what is only shown (a total) beside data, and point to it with an alias: text [alias] : ^[document].total. ' \
                'Closing a changed document asks whether to save it, and so does stopping the desktop; the quit verb and Ctrl-C do not ask, and log a warning. ' \
                'If on_write has an error, the save failed: a message box says why, and the document stays changed and open. on_write carries on after an error, as every script does, so a later line that writes the file still runs. ' \
                'Save (Cmd+S) and Revert are added to the menus (see menu_bar). With no on_write, nothing asks about changes.',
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
            on_validate [script] :
              if ^.data.title = 'Untitled' then return 'Give the book a title.'
            on_write [script] :
              show 'saving ' + ^.data.title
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
