# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The wx backend's [picker]: the box and button in the window, and the
# list they open. What's in the list, and what's picked, is kept by the
# DesktopPickList; these show it and pass on what a person does.
#
# The list opens as a sheet on a Mac (the window it's attached to can't
# be used), or as a window of its own, with the other one disabled.
# Neither waits: wx's loop, and so gloo's timers, run on.
#

module DesktopBackend

  #
  # A picker in a wx window: a box that can't be typed in, showing
  # what's picked, and a button. Either opens the list.
  #
  class WxPickerView < WxInputView

    BUTTON = 'Choose…'.freeze
    BUTTON_GAP = 8
    # With one on each line: the most lines before the box scrolls, and
    # the height of its border and margins.
    MAX_LINES = 6
    LINES_MARGIN = 8

    #
    # Make the picker in the panel, for its owner ([picker]).
    #
    def initialize( window_view, panel, settings, owner )
      super( window_view, owner )
      @one_per_line = settings[ :one_per_line ]
      @wx = ::Wx::Panel.new( panel.container )
      row = ::Wx::BoxSizer.new( ::Wx::HORIZONTAL )
      make_box( row )
      make_button( row )
      @wx.set_sizer( row )
      panel.add_item( @wx, settings, expand: panel.fields_fill?, one_line: !@one_per_line )
      update( settings, relayout: false )
    end

    #
    # Give the focus to the box.
    #
    def focus
      @box.set_focus
    end

    #
    # The picker's settings changed while the window is open.
    #
    def update( settings, relayout: true )
      @box.change_value( settings[ :text ] ) unless @box.get_value == settings[ :text ]
      size_to_lines( settings[ :text ] ) if @one_per_line
      show_state( settings, relayout )
    end

    #
    # Is its list open?
    #
    def list_open?
      return !@list_window.nil?
    end

    #
    # Open the list. Another one open in the same window is cancelled.
    #
    def open_list( list, title:, window: )
      @window_view.list_opening( self )
      sheet = !window && ::Wx::PLATFORM == 'WXOSX'
      # Noted before it opens, so the focus going to it isn't passed on.
      @list_window = WxPickerWindow.new( @window_view.backend, @window_view.frame, list, title, sheet ) { |values| list_done( values ) }
      @list_window.open
    end

    #
    # Close the list, changing nothing. Nothing if it isn't open. closing:
    # the window it's in is going too, so the focus isn't put back.
    #
    def cancel_list( closing: false )
      return unless list_open?

      close_list
      focus unless closing
    end


    private

    #
    # The box: read only, but it takes the focus. A click or Down opens
    # the list. On several lines, wx would keep Enter, so it's passed on
    # to the default button.
    #
    def make_box( row )
      style = ::Wx::TE_READONLY
      style |= ::Wx::TE_MULTILINE if @one_per_line
      @box = ::Wx::TextCtrl.new( @wx, style: style )
      @box.set_min_size( ::Wx::Size.new( WxFieldView::MIN_WIDTH, -1 ) )
      row.add( @box, 1, @one_per_line ? ::Wx::EXPAND : ::Wx::ALIGN_CENTER_VERTICAL )
      # Later, once wx has finished with the click.
      @box.evt_left_down { |_event| @window_view.backend.later { ask_to_open } }
      @box.evt_key_down { |event| key_pressed( event ) }
      watch_focus( @box )
    end

    #
    # The button.
    #
    def make_button( row )
      @button = ::Wx::Button.new( @wx, label: BUTTON )
      row.add( @button, 0, ::Wx::LEFT | ( @one_per_line ? ::Wx::ALIGN_TOP : ::Wx::ALIGN_CENTER_VERTICAL ), BUTTON_GAP )
      @button.evt_button( @button.id ) { ask_to_open }
      watch_focus( @button )
    end

    #
    # A key in the box: Down opens the list; any other as normal.
    #
    def key_pressed( event )
      key = event.get_key_code
      if key == ::Wx::K_DOWN
        ask_to_open
      elsif @one_per_line && [ ::Wx::K_RETURN, ::Wx::K_NUMPAD_ENTER ].include?( key )
        to_gloo { @owner.click_default_button }
      else
        event.skip
      end
    end

    #
    # A person wants the list open.
    #
    def ask_to_open
      to_gloo { @owner.open_list }
    end

    #
    # A person finished with the list (nil: cancelled).
    #
    def list_done( values )
      close_list
      focus
      to_gloo { @owner.view_finished( values ) }
    end

    #
    # Close the list's window.
    #
    def close_list
      list_window = @list_window
      @list_window = nil
      list_window.close
      @window_view.list_closed( self )
    end

    #
    # As tall as the lines it shows, up to MAX_LINES.
    #
    def size_to_lines( text )
      lines = [ text.lines.size, 1 ].max
      height = ( [ lines, MAX_LINES ].min * @box.get_char_height ) + LINES_MARGIN
      @box.set_min_size( ::Wx::Size.new( WxFieldView::MIN_WIDTH, height ) )
      @wx.invalidate_best_size
    end

    #
    # Run a person's action in gloo; not the focus moving to its own
    # list and back.
    #
    def watch_focus( control )
      control.evt_set_focus do |event|
        to_gloo { @owner.view_focused }
        event.skip
      end
      control.evt_kill_focus do |event|
        to_gloo { @owner.view_blurred } unless list_open?
        event.skip
      end
    end

  end

  #
  # The window with a picker's list: a search box, the rows, and Clear,
  # Cancel and OK. The cursor stays in the search box: Down and Up move
  # the highlight from there.
  #
  class WxPickerWindow

    WIDTH = 420
    HEIGHT = 460
    MARGIN = 12
    GAP = 8
    TICK_WIDTH = 28
    SEARCH_HINT = 'Search…'.freeze

    #
    # Make the window, over the frame, for the list (DesktopPickList).
    # Finished, it runs the block with the values picked, or nil if it
    # was cancelled.
    #
    def initialize( backend, frame, list, title, sheet, &on_done )
      @backend = backend
      @frame = frame
      @list = list
      @sheet = sheet
      @on_done = on_done
      @dialog = ::Wx::Dialog.new( frame, title: title, size: [ WIDTH, HEIGHT ],
                                         style: ::Wx::DEFAULT_DIALOG_STYLE | ::Wx::RESIZE_BORDER )
      outer = ::Wx::BoxSizer.new( ::Wx::VERTICAL )
      make_search( outer )
      make_rows( outer )
      make_buttons( outer )
      @dialog.set_sizer( outer )
      @dialog.layout
      @dialog.evt_char_hook { |event| key_pressed( event ) }
      @dialog.evt_close { |_event| done( nil ) }
    end

    #
    # Open it, with the cursor in the search box. It doesn't wait.
    #
    def open
      show_rows
      if @sheet
        @dialog.show_window_modal
      else
        @frame.enable( false )
        @dialog.centre_on_parent
        @dialog.show
      end
      @search.set_focus
    end

    #
    # Close it. The frame can be used again. Destroyed later, as this can
    # be one of its own events.
    #
    def close
      dialog = @dialog
      return unless dialog

      @dialog = nil
      if @sheet
        dialog.end_modal( ::Wx::ID_OK )
      else
        @frame.enable( true )
        dialog.hide
        @frame.raise_window
      end
      @backend.later { dialog.destroy }
    end


    private

    #
    # The search box. Enter chooses the highlighted row.
    #
    def make_search( outer )
      @search = ::Wx::TextCtrl.new( @dialog, style: ::Wx::TE_PROCESS_ENTER )
      @search.set_hint( SEARCH_HINT )
      outer.add( @search, 0, ::Wx::EXPAND | ::Wx::ALL, MARGIN )
      @search.evt_text( @search.id ) do
        @list.search( @search.get_value )
        show_rows
      end
      @search.evt_text_enter( @search.id ) { choose }
    end

    #
    # The rows, with a column of ticks when several can be picked.
    #
    def make_rows( outer )
      @rows = WxTableList.klass.new( @dialog, ::Wx::LC_NO_HEADER )
      @rows.insert_column( 0, '', ::Wx::LIST_FORMAT_CENTRE, TICK_WIDTH ) if @list.several?
      @rows.insert_column( text_column, '', ::Wx::LIST_FORMAT_LEFT, WIDTH - ( 2 * MARGIN ) - TICK_WIDTH )
      outer.add( @rows, 1, ::Wx::EXPAND | ::Wx::LEFT | ::Wx::RIGHT, MARGIN )
      @rows.evt_list_item_selected( @rows.id ) { |event| @list.highlight = event.get_index unless @showing }
      @rows.evt_list_item_activated( @rows.id ) do |event|
        @list.highlight = event.get_index
        choose
      end
      @rows.evt_size do |event|
        stretch_text
        event.skip
      end
    end

    #
    # Clear, Cancel and OK. OK isn't the default button: Enter chooses a
    # row.
    #
    def make_buttons( outer )
      row = ::Wx::BoxSizer.new( ::Wx::HORIZONTAL )
      add_button( row, 'Clear' ) { clear }
      row.add_stretch_spacer
      add_button( row, 'Cancel' ) { done( nil ) }
      row.add_spacer( GAP )
      add_button( row, 'OK' ) { done( @list.finished ) }
      outer.add( row, 0, ::Wx::EXPAND | ::Wx::ALL, MARGIN )
    end

    #
    # Add a button to the row; a click runs the block.
    #
    def add_button( row, label, &on_click )
      button = ::Wx::Button.new( @dialog, label: label )
      button.evt_button( button.id ) { on_click.call }
      row.add( button, 0 )
    end

    #
    # A key anywhere in the window: Esc cancels, Cmd-Return finishes, and
    # Down and Up move the highlight from the search box. Any other as
    # normal.
    #
    def key_pressed( event )
      key = event.get_key_code
      enter = [ ::Wx::K_RETURN, ::Wx::K_NUMPAD_ENTER ].include?( key )
      if key == ::Wx::K_ESCAPE then done( nil )
      elsif enter && event.cmd_down then done( @list.finished )
      elsif key == ::Wx::K_DOWN && @search.has_focus then move( 1 )
      elsif key == ::Wx::K_UP && @search.has_focus then move( -1 )
      else event.skip
      end
    end

    #
    # Move the highlight.
    #
    def move( count )
      @list.move( count )
      show_highlight
    end

    #
    # Choose the highlighted row: finished, or with several, ready for
    # the next search (typing replaces the text).
    #
    def choose
      return done( @list.finished ) if @list.choose

      show_rows
      @search.select_all
    end

    #
    # Clear what's picked: finished, or with several, no ticks.
    #
    def clear
      @list.clear ? done( [] ) : show_rows
    end

    #
    # A person is done with the list. Only once: closing it can send
    # another event.
    #
    def done( values )
      @on_done.call( values ) if @dialog
    end

    #
    # Show the list's rows.
    #
    def show_rows
      @rows.rows = @list.rows
      @rows.set_item_count( @rows.rows.size )
      @rows.refresh
      show_highlight
    end

    #
    # Highlight the list's row, and scroll to it. wx fires its selected
    # event for this too; @showing keeps it from being taken for a
    # person's.
    #
    def show_highlight
      return unless @list.highlight

      @showing = true
      state = ::Wx::LIST_STATE_SELECTED | ::Wx::LIST_STATE_FOCUSED
      @rows.set_item_state( @list.highlight, state, state )
      @rows.ensure_visible( @list.highlight )
    ensure
      @showing = false
    end

    #
    # The position of the text's column.
    #
    def text_column
      return @list.several? ? 1 : 0
    end

    #
    # The text fills the width left by the ticks.
    #
    def stretch_text
      room = @rows.get_client_size.width - ( @list.several? ? TICK_WIDTH : 0 )
      @rows.set_column_width( text_column, room ) if room.positive?
    end

  end

end
