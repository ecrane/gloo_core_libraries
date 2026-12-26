# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The wx backend's menus. The app has one menu bar (Design Q8), but wx
# needs a menu bar of its own for each window, so the same one is made
# for each, and on a Mac once more for when no window is open. They're
# all made again when anything on them changes.
#
# Every menu event reaches the wx app, where the item chosen is looked
# up and gloo runs (through the backend's run_gloo). The Edit menu's
# items are wx's own: a text control in front handles them.
#
# On a Mac, wx moves About and Quit into the app menu, and macOS adds
# Hide, Hide Others and Show All there. macOS also takes over a menu
# titled Window, with its own items (Minimize, Zoom, the open windows),
# and drops others put there: so Close goes at the end of the app's
# first menu (as Terminal's Close is in its Shell menu), or in a File
# menu if the app has none.
#

module DesktopBackend
  class WxMenus

    # The first wx id for menu items.
    FIRST_ID = 20_000

    # The Window menu's own items.
    MINIMIZE = 'Minimize'.freeze
    ZOOM = 'Zoom'.freeze
    CLOSE = 'Close'.freeze
    SAVE = 'Save'.freeze
    REVERT = 'Revert'.freeze

    MODIFIER_NAMES = { cmd: 'Ctrl', ctrl: 'RawCtrl', alt: 'Alt', shift: 'Shift' }.freeze
    KEY_NAMES = { 'Backspace' => 'Back', 'PageUp' => 'PgUp', 'PageDown' => 'PgDn' }.freeze

    #
    # Set up the menus for the backend.
    #
    def initialize( backend )
      @backend = backend
      @spec = nil
      @ids = {}.compare_by_identity
      @owners = {}
      @next_id = FIRST_ID
      @window_ids = {}
      @bound = false
      @enabled = { SAVE => false, REVERT => false }
    end

    #
    # Is this a Mac?
    #
    def self.mac?
      return ::Wx::PLATFORM == 'WXOSX'
    end

    #
    # The menu bar's shortcut text for wx (Cmd is wx's Ctrl), or nil.
    #
    def self.accelerator( shortcut )
      return nil unless shortcut

      mods = %i[ctrl alt shift cmd].select { |m| shortcut[ m ] }.map { |m| MODIFIER_NAMES[ m ] }
      key = KEY_NAMES.fetch( shortcut[ :key ], shortcut[ :key ] )
      return ( mods + [ key ] ).join( '+' )
    end

    #
    # Use these menus (the menu bar's spec) from now on: on every open
    # window, and on a Mac, with none open.
    #
    def set( spec )
      bind_events
      @spec = spec
      app = ::Wx.get_app
      app.set_app_display_name( spec[ :app_name ].to_s ) unless spec[ :app_name ].to_s.empty?
      @backend.window_views.each { |view| attach( view.frame ) }
      return unless WxMenus.mac?

      @common_bar = build
      ::Wx::MenuBar.mac_set_common_menu_bar( @common_bar )
      tidy_app_menu( @common_bar )
    end

    #
    # Give the window's frame its own copy of the menu bar.
    #
    def attach( frame )
      return unless @spec

      bar = build
      frame.set_menu_bar( bar )
      tidy_app_menu( bar )
    end

    #
    # Can Save, and Revert, be chosen now? On every window's menu bar.
    #
    def enable_save( save, revert )
      now = { SAVE => save, REVERT => revert }
      return if now == @enabled

      @enabled = now
      return unless @spec && @spec[ :save ]

      bars = @backend.window_views.filter_map { |view| view.frame&.get_menu_bar }
      bars << @common_bar if @common_bar
      bars.each { |bar| @enabled.each { |command, on| bar.enable( window_id( command ), on ) } }
    end

    #
    # Choose the item, as a person would: the same wx event the menu
    # sends.
    #
    def choose( owner )
      id = @ids[ owner ]
      return @backend.run_gloo { @backend.app.menu_chosen( owner ) } unless id

      event = ::Wx::CommandEvent.new( ::Wx::EVT_MENU, id )
      ::Wx.get_app.process_event( event )
    end


    private

    #
    # On a Mac, wx starts the app menu with a greyed-out item named for
    # the app (and a divider): take them out, so it starts with About,
    # as Mac apps do.
    #
    def tidy_app_menu( bar )
      return unless WxMenus.mac?

      menu = bar.osx_get_apple_menu
      return unless menu

      first = menu.get_menu_items.first
      return unless first && !first.is_separator && !first.is_enabled

      menu.destroy( first )
      divider = menu.get_menu_items.first
      menu.destroy( divider ) if divider&.is_separator
    end

    #
    # Hear every menu event, once.
    #
    def bind_events
      return if @bound

      @bound = true
      ::Wx.get_app.evt_menu( ::Wx::ID_ANY ) { |event| chosen( event ) }
    end

    #
    # A menu item was chosen: run what it does. Anything that isn't
    # ours (the Edit menu, wx's own) goes on to wx.
    #
    def chosen( event )
      id = event.id
      app = @backend.app
      if @owners.key?( id )
        @backend.run_gloo { app.menu_chosen( @owners[ id ] ) }
      elsif id == ::Wx::ID_ABOUT
        @backend.run_gloo { app.about_chosen }
      elsif id == ::Wx::ID_EXIT
        @backend.run_gloo { app.quit_chosen }
      elsif @window_ids.key?( id )
        window_command( @window_ids[ id ] )
      else
        event.skip
      end
    end

    #
    # One of the Window menu's own items, on the window in front.
    #
    def window_command( command )
      return @backend.run_gloo { @backend.app.save_chosen } if command == SAVE
      return @backend.run_gloo { @backend.app.revert_chosen } if command == REVERT

      view = @backend.front_view
      return unless view&.open?

      frame = view.frame
      case command
      when MINIMIZE then frame.iconize( true )
      when ZOOM then frame.maximize( !frame.is_maximized )
      # With a picker's list open, Close closes that, not the window.
      when CLOSE then view.cancel_list || view.close
      end
    end

    #
    # A new wx menu bar from the spec.
    #
    def build
      bar = ::Wx::MenuBar.new
      menus = @spec[ :menus ].map { |m| [ build_menu( m, true ), m[ :title ] ] }
      menus = [ [ ::Wx::Menu.new, 'File' ] ] if menus.empty? && first_menu_items?
      add_save( menus.first&.first )
      add_close( menus.first&.first )
      add_app_items( menus.first&.first )
      menus.each { |menu, title| bar.append( menu, escape( title ) ) }
      bar.append( edit_menu, '&Edit' ) if @spec[ :edit_menu ]
      bar.append( window_menu, '&Window' ) if @spec[ :window_menu ]
      return bar
    end

    #
    # A wx menu from a menu's spec. A disabled menu disables everything
    # in it.
    #
    def build_menu( spec, enabled )
      enabled &&= spec[ :enabled ]
      menu = ::Wx::Menu.new
      spec[ :items ].each do |item|
        case item[ :kind ]
        when :divider then menu.append_separator
        when :menu
          sub = menu.append_sub_menu( build_menu( item, enabled ), escape( item[ :title ] ) )
          sub.enable( enabled && item[ :enabled ] )
        when :item then add_item( menu, item, enabled )
        end
      end
      return menu
    end

    #
    # Add a menu item, with its shortcut.
    #
    def add_item( menu, item, enabled )
      id = id_for( item[ :owner ] )
      label = escape( item[ :label ] )
      accel = WxMenus.accelerator( item[ :shortcut ] )
      label = "#{label}\t#{accel}" if accel
      menu.append( id, label ).enable( enabled && item[ :enabled ] )
    end

    #
    # Does anything go in the app's first menu (Close, About, Quit)?
    #
    def first_menu_items?
      return @spec[ :save ] || @spec[ :close ] || @spec[ :about ] || @spec[ :quit ]
    end

    #
    # Save (Cmd+S) and Revert, on the document in front, just above
    # Close.
    #
    def add_save( menu )
      return unless menu && @spec[ :save ]

      menu.append_separator unless menu.get_menu_item_count.zero?
      menu.append( window_id( SAVE ), "#{SAVE}\tCtrl+S" ).enable( @enabled[ SAVE ] )
      menu.append( window_id( REVERT ), REVERT ).enable( @enabled[ REVERT ] )
    end

    #
    # Close (Cmd+W), on the window in front, at the end of the app's
    # first menu.
    #
    def add_close( menu )
      return unless menu && @spec[ :close ]

      menu.append_separator unless @spec[ :save ] || menu.get_menu_item_count.zero?
      menu.append( window_id( CLOSE ), "#{CLOSE}\tCtrl+W" )
    end

    #
    # About and Quit. On a Mac, wx moves them to the app menu; elsewhere
    # they end the app's first menu.
    #
    def add_app_items( menu )
      return unless menu && ( @spec[ :about ] || @spec[ :quit ] )

      name = escape( @spec[ :app_name ].to_s )
      menu.append_separator unless WxMenus.mac? || menu.get_menu_item_count.zero?
      menu.append( ::Wx::ID_ABOUT, "About #{name}".strip ) if @spec[ :about ]
      menu.append( ::Wx::ID_EXIT, "#{"Quit #{name}".strip}\tCtrl+Q" ) if @spec[ :quit ]
    end

    #
    # The Edit menu: wx's own items, which text controls handle.
    #
    def edit_menu
      menu = ::Wx::Menu.new
      menu.append( ::Wx::ID_UNDO )
      menu.append_separator
      [ ::Wx::ID_CUT, ::Wx::ID_COPY, ::Wx::ID_PASTE ].each { |id| menu.append( id ) }
      menu.append_separator
      menu.append( ::Wx::ID_SELECTALL )
      return menu
    end

    #
    # The Window menu: Minimize and Zoom, on the window in front. On a
    # Mac, macOS fills it in with its own.
    #
    def window_menu
      menu = ::Wx::Menu.new
      menu.append( window_id( MINIMIZE ), "#{MINIMIZE}\tCtrl+M" )
      menu.append( window_id( ZOOM ), ZOOM )
      return menu
    end

    #
    # The wx id for a menu item, the same each time the menus are made.
    #
    def id_for( owner )
      return @ids[ owner ] if @ids.key?( owner )

      id = new_id
      @ids[ owner ] = id
      @owners[ id ] = owner
      return id
    end

    #
    # The wx id for one of the Window menu's own items.
    #
    def window_id( command )
      found = @window_ids.key( command )
      return found if found

      id = new_id
      @window_ids[ id ] = command
      return id
    end

    #
    # A new wx id.
    #
    def new_id
      id = @next_id
      @next_id += 1
      return id
    end

    #
    # Text for a menu: & is shown as itself, not taken as wx's mnemonic.
    #
    def escape( text )
      return text.to_s.gsub( '&', '&&' )
    end

  end
end
