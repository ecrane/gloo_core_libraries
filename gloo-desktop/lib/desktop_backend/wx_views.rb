# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The wx backend's views: a window is a wx frame with one wx panel
# filling it; the window's controls are children of that panel, laid
# out by sizers. A [panel] is a sizer (it has no wx window of its own),
# so panels nest without nesting wx windows.
#
# Every call back into gloo (closing, shown, a click) goes through the
# backend's run_gloo, so Ctrl-C stops that script and an error can't
# reach wx's own code.
#

module DesktopBackend

  # The space around each control, in pixels.
  WX_MARGIN = 8

  #
  # A control in a wx window: what was made for it, and for a panel,
  # the sizer its children go in.
  #
  class WxControlView

    attr_reader :control, :sizer

    #
    # Set up the view of a wx control (nil for a panel) and its sizer
    # (for a panel).
    #
    def initialize( control, sizer = nil )
      @control = control
      @sizer = sizer
    end

    #
    # Click the button, as a person would: the same wx event a click
    # sends, so it runs on_click the same way.
    #
    def click
      event = ::Wx::CommandEvent.new( ::Wx::EVT_BUTTON, @control.id )
      @control.event_handler.process_event( event )
    end

  end

  #
  # A wx window.
  #
  class WxWindowView

    attr_reader :owner

    #
    # Make the window (not shown yet) for its owner (the [window]
    # object), with its settings.
    #
    def initialize( backend, owner, title:, width:, height:, resizable: )
      @backend = backend
      @owner = owner
      @frame = ::Wx::Frame.new( nil, title: title, size: [ width, height ], style: frame_style( resizable ) )
      @panel = ::Wx::Panel.new( @frame )
      @root = ::Wx::BoxSizer.new( ::Wx::VERTICAL )
      @panel.set_sizer( @root )
      @frame.evt_close { |_event| closing }
    end

    #
    # Is the window open?
    #
    def open?
      return !@frame.nil?
    end

    #
    # Add a panel to the parent (a panel view, or nil for the window).
    # Vertical is the only layout for now.
    #
    def add_panel( parent, layout: )
      sizer = ::Wx::BoxSizer.new( ::Wx::VERTICAL )
      sizer_of( parent ).add( sizer, 0, ::Wx::EXPAND )
      return WxControlView.new( nil, sizer )
    end

    #
    # Add a label to the parent.
    #
    def add_label( parent, text: )
      label = ::Wx::StaticText.new( @panel, label: text )
      sizer_of( parent ).add( label, 0, ::Wx::ALL, WX_MARGIN )
      return WxControlView.new( label )
    end

    #
    # Add a button to the parent; a click runs the block (in gloo).
    #
    def add_button( parent, label:, &on_click )
      button = ::Wx::Button.new( @panel, label: label )
      sizer_of( parent ).add( button, 0, ::Wx::ALL, WX_MARGIN )
      backend = @backend
      button.evt_button( button.id ) { backend.run_gloo( &on_click ) }
      return WxControlView.new( button )
    end

    #
    # Show the window, centred. The owner hears it's shown once it's on
    # screen: after wx has drawn it.
    #
    def show
      @panel.layout
      @frame.centre
      @frame.show
      ::Wx.get_app.call_after { @backend.run_gloo { @owner.view_shown } if open? }
    end

    #
    # Bring the window to the front.
    #
    def to_front
      @frame&.raise_window
    end

    #
    # Close the window, the same way its close button does.
    #
    def close
      @frame&.close
    end


    private

    #
    # The frame's style: resizable or not.
    #
    def frame_style( resizable )
      return ::Wx::DEFAULT_FRAME_STYLE if resizable

      return ::Wx::DEFAULT_FRAME_STYLE & ~( ::Wx::RESIZE_BORDER | ::Wx::MAXIMIZE_BOX )
    end

    #
    # The sizer for the parent: a panel's, or the window's own.
    #
    def sizer_of( parent )
      return parent ? parent.sizer : @root
    end

    #
    # The window is closing (its close button, Cmd-W, close): the owner
    # hears closing while the window is still there, then it's gone,
    # then closed. Not twice.
    #
    def closing
      return unless @frame

      @backend.run_gloo { @owner.view_closing }
      frame = @frame
      @frame = nil
      frame.destroy
      @backend.run_gloo { @owner.view_closed }
    end

  end

end
