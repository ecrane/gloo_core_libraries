# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The fake backend's views: windows and controls with no screen. They
# keep what they were given (kind, settings, children) and every
# update, so a unit test can look, and they call the owner back as the
# real ones do, at once: shown as soon as it's shown, closing and
# closed as soon as it's closed, and a click runs the control's block.
#

module DesktopBackend

  #
  # A control (a panel, label, button, image or link) in a fake window.
  #
  class FakeControlView

    attr_reader :kind, :settings, :children, :updates, :row_labels

    #
    # Set up the control: its kind (:panel, :label, :button, :image,
    # :link), its settings, and for a button, image or link, the block
    # a click runs.
    #
    def initialize( kind, settings, &on_click )
      @kind = kind
      @settings = settings
      @on_click = on_click
      @children = []
      @row_labels = []
      @updates = 0
    end

    #
    # Add the label of the next control to a form panel.
    #
    def add_row_label( settings )
      @row_labels << FakeControlView.new( :row_label, settings )
      return @row_labels.last
    end

    #
    # Click the control, as a person would.
    #
    def click
      @on_click&.call
    end

    #
    # The control's settings changed while the window is open.
    #
    def update( settings )
      @settings = settings
      @updates += 1
    end

  end

  #
  # A table in a fake window. A person selecting a row, opening one
  # (double-click, Enter) or clicking a heading calls the owner back, at
  # once. A selection the table makes itself (settings[:selected]) isn't
  # reported back.
  #
  class FakeTableView < FakeControlView

    #
    # Set up the table for its owner, with its settings.
    #
    def initialize( settings, owner )
      super( :table, settings )
      @owner = owner
    end

    #
    # Select the row at a position on screen, as a person would.
    #
    def select_row( index )
      @settings = @settings.merge( selected: index )
      @owner.view_selected( index )
    end

    #
    # Open the row at a position on screen (double-click, or Enter), as a
    # person would: it's selected first.
    #
    def open_row( index )
      select_row( index ) unless @settings[ :selected ] == index
      @owner.view_opened( index )
    end

    #
    # Type in the search box, as a person would: the box holds the text.
    #
    def type_in_filter( text )
      @owner.view_filtered( text )
    end

    #
    # Press Enter in the search box, as a person would.
    #
    def enter_in_filter
      @owner.view_filter_entered
    end

    #
    # Click a column's heading, as a person would.
    #
    def click_heading( column )
      @owner.view_sorted( column )
    end

  end

  #
  # An input control in a fake window. What a person does calls the
  # owner back, at once. Here, what they share: the focus arriving and
  # leaving.
  #
  class FakeInputView < FakeControlView

    #
    # Set up the control for its owner, with its settings.
    #
    def initialize( kind, window_view, settings, owner )
      super( kind, settings )
      @window_view = window_view
      @owner = owner
    end

    #
    # Give the control the focus.
    #
    def focus
      @window_view.move_focus( self )
    end

    #
    # The focus arrived.
    #
    def focused
      @owner.view_focused
    end

    #
    # The focus left.
    #
    def blurred
      @owner.view_blurred
    end

  end

  #
  # A field in a fake window.
  #
  class FakeFieldView < FakeInputView

    #
    # Type, as a person would: the field holds the text.
    #
    def type( text )
      @settings = @settings.merge( text: text )
      @owner.view_entered( text )
    end

    #
    # Press Enter in a field that uses it, as a person would.
    #
    def press_enter
      @owner.view_submitted
    end

  end

  #
  # A checkbox in a fake window.
  #
  class FakeCheckboxView < FakeInputView

    #
    # Click the checkbox, as a person would: it's ticked, or unticked.
    #
    def click
      @settings = @settings.merge( checked: !@settings[ :checked ] )
      @owner.view_entered( @settings[ :checked ] )
    end

  end

  #
  # A drop-down in a fake window.
  #
  class FakeChoiceView < FakeInputView

    #
    # Pick the option at a position, as a person would.
    #
    def pick( index )
      @settings = @settings.merge( picked: index )
      @owner.view_picked( index )
    end

  end

  #
  # A date picker in a fake window.
  #
  class FakeDatePickerView < FakeInputView

    #
    # Pick a date (nil for none), as a person would.
    #
    def pick( date )
      @settings = @settings.merge( date: date )
      @owner.view_entered( date )
    end

  end

  #
  # A picker in a fake window, and its list when it's open. What a person
  # does there is passed on as the real one does.
  #
  class FakePickerView < FakeInputView

    # The list open now (a DesktopPickList), and how it was opened.
    attr_reader :list, :list_settings

    #
    # Click the button, as a person would.
    #
    def click
      @owner.open_list
    end

    #
    # Is its list open?
    #
    def list_open?
      return !@list.nil?
    end

    #
    # Open the list. Another one open in the same window is cancelled.
    #
    def open_list( list, title:, window: )
      @window_view.list_opening( self )
      @list = list
      @list_settings = { title: title, window: window }
    end

    #
    # Close the list, changing nothing.
    #
    def cancel_list( closing: false )
      @list = nil
      @window_view.list_closed( self )
    end

    #
    # Type in the list's search box, as a person would.
    #
    def search( text )
      @list.search( text )
    end

    #
    # Press Enter in the list, as a person would: on the highlighted row.
    #
    def press_enter
      finish( @list.finished ) if @list.choose
    end

    #
    # Click the list's Clear, as a person would.
    #
    def click_clear
      finish( [] ) if @list.clear
    end

    #
    # Click the list's OK, as a person would.
    #
    def click_ok
      finish( @list.finished )
    end

    #
    # Click the list's Cancel, as a person would.
    #
    def click_cancel
      finish( nil )
    end


    private

    #
    # A person is done with the list.
    #
    def finish( values )
      cancel_list
      @owner.view_finished( values )
    end

  end

  #
  # A fake window. The window's own root holds its controls.
  #
  class FakeWindowView

    attr_reader :owner, :settings, :root, :front_count

    #
    # Set up the window for its owner (the [window] object), with its
    # settings (title, width, height, resizable, position).
    #
    def initialize( owner, settings )
      @owner = owner
      @settings = settings
      @root = FakeControlView.new( :root, {} )
      @open = true
      @shown = false
      @front_count = 0
    end

    #
    # Is the window open?
    #
    def open?
      return @open
    end

    #
    # Has the window been shown?
    #
    def shown?
      return @shown
    end

    #
    # Add a panel to the parent (a panel view, or nil for the window).
    #
    def add_panel( parent, settings )
      return add( parent, FakeControlView.new( :panel, settings ) )
    end

    #
    # Add a label to the parent.
    #
    def add_label( parent, settings )
      return add( parent, FakeControlView.new( :label, settings ) )
    end

    #
    # Add a button to the parent; a click runs the block.
    #
    def add_button( parent, settings, &on_click )
      return add( parent, FakeControlView.new( :button, settings, &on_click ) )
    end

    #
    # Add an image to the parent; a click runs the block.
    #
    def add_image( parent, settings, &on_click )
      return add( parent, FakeControlView.new( :image, settings, &on_click ) )
    end

    #
    # Add a link to the parent; a click runs the block.
    #
    def add_link( parent, settings, &on_click )
      return add( parent, FakeControlView.new( :link, settings, &on_click ) )
    end

    #
    # Add a table to the parent, for its owner ([table_view]).
    #
    def add_table( parent, settings, owner )
      return add( parent, FakeTableView.new( settings, owner ) )
    end

    #
    # Add a field to the parent, for its owner ([field]).
    #
    def add_field( parent, settings, owner )
      return add( parent, FakeFieldView.new( :field, self, settings, owner ) )
    end

    #
    # Add a checkbox to the parent, for its owner ([checkbox]).
    #
    def add_checkbox( parent, settings, owner )
      return add( parent, FakeCheckboxView.new( :checkbox, self, settings, owner ) )
    end

    #
    # Add a drop-down to the parent, for its owner ([choice]).
    #
    def add_choice( parent, settings, owner )
      return add( parent, FakeChoiceView.new( :choice, self, settings, owner ) )
    end

    #
    # Add a date picker to the parent, for its owner ([date_picker]).
    #
    def add_date_picker( parent, settings, owner )
      return add( parent, FakeDatePickerView.new( :date_picker, self, settings, owner ) )
    end

    #
    # Add a picker to the parent, for its owner ([picker]).
    #
    def add_picker( parent, settings, owner )
      return add( parent, FakePickerView.new( :picker, self, settings, owner ) )
    end

    #
    # A picker's list is opening: another one still open in this window
    # is cancelled.
    #
    def list_opening( picker )
      cancel_list
      @open_list = picker
    end

    #
    # A picker's list has closed.
    #
    def list_closed( picker )
      @open_list = nil if @open_list.equal?( picker )
    end

    #
    # Cancel the picker's list that's open. True if there was one.
    # closing: this window is going too.
    #
    def cancel_list( closing: false )
      return false unless @open_list

      @open_list.cancel_list( closing: closing )
      return true
    end

    #
    # Move the focus to a control: it leaves the one that had it first.
    #
    def move_focus( control )
      return if control.equal?( @focus )

      last = @focus
      @focus = control
      last&.blurred
      control.focused
    end

    #
    # Show the window: with no screen, it's shown at once.
    #
    def show
      @shown = true
      @owner.view_activated
      @owner.view_shown
    end

    #
    # Where the window is, or nil while it fills the screen.
    #
    def place
      return nil if @full_screen

      x, y = @settings[ :position ]
      return { x: x, y: y, width: @settings[ :width ], height: @settings[ :height ] }
    end

    #
    # Move and resize the window, as a person would (for tests).
    #
    def move_to( x, y, width = @settings[ :width ], height = @settings[ :height ] )
      @settings = @settings.merge( position: [ x, y ], width: width, height: height )
    end

    #
    # Make the window fill the screen, as a person would (for tests).
    #
    def fill_screen
      @full_screen = true
    end

    #
    # Bring the window to the front.
    #
    def to_front
      @front_count += 1
      @owner.view_activated
    end

    #
    # The window's settings changed while it's open (its title).
    #
    def update( settings )
      @settings = @settings.merge( settings )
    end

    #
    # Close the window: closing, then gone, then closed. Nothing if it's
    # already closed.
    #
    def close
      return unless @open && @owner.may_close?

      @owner.view_closing
      cancel_list( closing: true )
      @open = false
      @owner.view_closed
    end


    private

    #
    # Add the control to the parent, or to the window's root.
    #
    def add( parent, control )
      ( parent || @root ).children << control
      return control
    end

  end

end
