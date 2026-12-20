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

    attr_reader :kind, :settings, :children, :updates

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
      @updates = 0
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
  # A fake window. The window's own root holds its controls.
  #
  class FakeWindowView

    attr_reader :owner, :settings, :root, :front_count

    #
    # Set up the window for its owner (the [window] object), with its
    # settings (title, width, height, resizable).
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
    # Show the window: with no screen, it's shown at once.
    #
    def show
      @shown = true
      @owner.view_activated
      @owner.view_shown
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
      return unless @open

      @owner.view_closing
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
