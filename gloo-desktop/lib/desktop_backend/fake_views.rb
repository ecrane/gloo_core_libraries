# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The fake backend's views: windows and controls with no screen. They
# keep what they were given (kind, settings, children), so a unit test
# can look, and they call the owner back as the real ones do, at once:
# shown as soon as it's shown, closing and closed as soon as it's
# closed, and a click runs the button's block.
#

module DesktopBackend

  #
  # A control (a panel, label or button) in a fake window.
  #
  class FakeControlView

    attr_reader :kind, :settings, :children

    #
    # Set up the control: its kind (:panel, :label, :button), its
    # settings, and for a button, the block a click runs.
    #
    def initialize( kind, settings, &on_click )
      @kind = kind
      @settings = settings
      @on_click = on_click
      @children = []
    end

    #
    # Click the button, as a person would.
    #
    def click
      @on_click&.call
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
    def add_panel( parent, layout: )
      return add( parent, FakeControlView.new( :panel, { layout: layout } ) )
    end

    #
    # Add a label to the parent.
    #
    def add_label( parent, text: )
      return add( parent, FakeControlView.new( :label, { text: text } ) )
    end

    #
    # Add a button to the parent; a click runs the block.
    #
    def add_button( parent, label:, &on_click )
      return add( parent, FakeControlView.new( :button, { label: label }, &on_click ) )
    end

    #
    # Show the window: with no screen, it's shown at once.
    #
    def show
      @shown = true
      @owner.view_shown
    end

    #
    # Bring the window to the front.
    #
    def to_front
      @front_count += 1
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
