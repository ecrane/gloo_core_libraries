# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The app's menu bar: [menu_bar], the desktop's menu_bar child (or an
# alias to one). One menu bar for the whole app (Design Q8): on a Mac
# it's at the top of the screen; on Windows and Linux, in each window.
#
# Its items are the app's own menus. gloo-desktop adds the standard
# ones, each switched off by setting its include_ to false:
#   include_about        About (the app menu on a Mac): runs the
#                        desktop's on_about, or shows a simple About box
#   include_quit         Quit (the app menu on a Mac): stops the desktop
#   include_edit_menu    Edit: Undo, Cut, Copy, Paste, Select All
#   include_window_menu  Window: Minimize, Zoom, and on a Mac what macOS
#                        adds (the open windows, Bring All to Front)
#   include_save         Save (Cmd+S) and Revert, on the document in
#                        front, just above Close; only in an app that
#                        has a [document]
#   include_close        Close (Cmd+W), on the window in front: at the
#                        end of the app's first menu (as Terminal's is in
#                        its Shell menu), or in a File menu if the app
#                        has no menus
# On a Mac, the app menu's Hide, Hide Others and Show All come from
# macOS, and so does Quit (include_quit can't take it away).
#

class DesktopMenuBar < Gloo::Core::Obj

  include DesktopMenuPart

  KEYWORD = 'menu_bar'.freeze
  KEYWORD_SHORT = 'menu_bar'.freeze
  INCLUDE_ABOUT = 'include_about'.freeze
  INCLUDE_QUIT = 'include_quit'.freeze
  INCLUDE_EDIT_MENU = 'include_edit_menu'.freeze
  INCLUDE_WINDOW_MENU = 'include_window_menu'.freeze
  INCLUDE_CLOSE = 'include_close'.freeze
  INCLUDE_SAVE = 'include_save'.freeze
  SWITCHES = [ INCLUDE_ABOUT, INCLUDE_QUIT, INCLUDE_EDIT_MENU, INCLUDE_WINDOW_MENU, INCLUDE_CLOSE, INCLUDE_SAVE ].freeze

  # The settings followed while the desktop is running.
  FOLLOWED = SWITCHES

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
  # Is the standard menu or item switched on? Yes, unless it's false.
  #
  def include?( switch )
    return find_child_value( switch ) != false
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
    @engine.factory.create_can ITEMS, self
  end


  # ---------------------------------------------------------------------
  #    The menus
  # ---------------------------------------------------------------------

  #
  # The whole menu bar, as the backend wants it. Every part shown is
  # added to parts, so the desktop follows its settings.
  #
  def menu_spec( parts )
    parts << self
    return {
      menus: items_spec( parts ),
      about: include?( INCLUDE_ABOUT ),
      quit: include?( INCLUDE_QUIT ),
      edit_menu: include?( INCLUDE_EDIT_MENU ),
      window_menu: include?( INCLUDE_WINDOW_MENU ),
      close: include?( INCLUDE_CLOSE ),
      save: include?( INCLUDE_SAVE )
    }
  end


  # ---------------------------------------------------------------------
  #    Object Documentation
  # ---------------------------------------------------------------------

  #
  # Get the object's documentation data.
  #
  def self.doc_data
    {
      :name => KEYWORD,
      :shortcut => KEYWORD_SHORT,
      :description => 'The app\'s menu bar: the desktop\'s menu_bar child, or an alias to one. ' \
                      'One for the whole app: at the top of the screen on a Mac, in each window on Windows and Linux.',
      :children => [
        '{items} (container) — the app\'s menus, in order. An alias to a menu works too.',
        '{include_about} (boolean) — an About item (in the app menu on a Mac). Missing means yes.',
        '{include_quit} (boolean) — a Quit item. Missing means yes. On a Mac, macOS always has one.',
        '{include_edit_menu} (boolean) — the Edit menu: Undo, Cut, Copy, Paste, Select All. Missing means yes.',
        '{include_window_menu} (boolean) — the Window menu: Minimize, Zoom (on a Mac, with what macOS adds). Missing means yes.',
        '{include_save} (boolean) — Save (Cmd+S) and Revert, just above Close, for the document in front. Only in an app with a [document]. Missing means yes.',
        '{include_close} (boolean) — a Close item (Cmd+W) for the window in front, at the end of the app\'s first menu, or in a File menu if the app has no menus. Missing means yes.'
      ],
      :errors => [
        'A warning for an item that is not a menu ({item} is not a menu, menu item or divider, so it is not shown.)'
      ],
      :notes => 'About runs the desktop\'s on_about, or shows a simple About box with the app\'s name. ' \
                'Quit stops the desktop: its windows close, and gloo quits. ' \
                'On a Mac, Cut, Copy and Paste in text come from the Edit menu: keep it unless the app has no text to edit. ' \
                'The menus are made when the desktop starts; while it runs, a change to a menu\'s or item\'s settings shows at once.',
      :examples => <<~EXAMPLES.strip
        app [can] :
          desktop [desktop] :
            menu_bar [menu_bar] :
              items [can] :
                scriptorium [menu] :
                  title [string] : Scriptorium
                  items [can] :
                    info [mitem] :
                      label [string] : Info
                      shortcut [string] : Cmd+I
                      do [script] :
                        tell info to open
      EXAMPLES
    }
  end

end
