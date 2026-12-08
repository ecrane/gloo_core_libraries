# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# The menu bar, menus, menu items, shortcuts, About, Quit and
# front_window, on the fake backend.
#
class DesktopMenusTest < BaseEngineTest

  include DesktopTestHelpers

  # A desktop with a menu bar, and two windows.
  APP = <<~GLOO.freeze
    log [text] :
    d [desktop] :
      name [string] : Tester
      on_last_window [script] :
        put log + 'last ' into log
      menu_bar [menu_bar] :
        items [can] :
          main [menu] :
            title [string] : Main
            items [can] :
              hello [mitem] :
                label [string] : Hello
                shortcut [string] : Cmd+H
                do [script] :
                  put log + 'hello ' into log
              div1 [divider] :
              more [menu] :
                title [string] : More
                items [can] :
                  deep [mitem] :
                    do [script] :
                      put log + 'deep ' into log
          other [alias] : other_menu
    other_menu [menu] :
      title [string] : Other
      items [can] :
    one [window] :
    two [window] :
  GLOO

  #
  # The fake backend.
  #
  def backend
    return obj( 'd' ).backend
  end

  #
  # The menus as the backend has them.
  #
  def menus
    return backend.menus
  end

  #
  # What the scripts noted.
  #
  def log
    return obj( 'log' ).value
  end

  #
  # The path front_window points to.
  #
  def front
    return obj( 'd' ).find_child( 'front_window' ).value
  end

  ITEM = 'd.menu_bar.items.main.items.hello'.freeze


  # ---------------------------------------------------------------------
  #    The types
  # ---------------------------------------------------------------------

  def test_typenames
    assert_equal 'menu_bar', DesktopMenuBar.typename
    assert_equal 'menu', DesktopMenu.typename
    assert_equal 'menu_item', DesktopMenuItem.typename
    assert_equal 'mitem', DesktopMenuItem.short_typename
    assert_equal 'divider', DesktopDivider.typename
    %w[menu_bar menu menu_item mitem divider].each { |name| assert @dic.find_obj( name ), name }
  end

  def test_doc_data
    [ DesktopMenuBar, DesktopMenu, DesktopMenuItem, DesktopDivider ].each do |type|
      data = type.doc_data
      assert_equal type.typename, data[ :name ]
      refute_empty data[ :examples ]
    end
  end

  def test_default_children
    run_cmd 'create mb as menu_bar'
    run_cmd 'create m as menu'
    run_cmd 'create i as mitem'
    assert obj( 'mb.items' )
    assert obj( 'm.title' )
    assert obj( 'm.items' )
    %w[label shortcut do].each { |child| assert obj( "i.#{child}" ), child }
  end


  # ---------------------------------------------------------------------
  #    Shortcuts
  # ---------------------------------------------------------------------

  def shortcut( text )
    return DesktopShortcut.read( text )
  end

  def test_shortcuts
    assert_equal( { key: 'I', cmd: true, ctrl: false, alt: false, shift: false }, shortcut( 'Cmd+I' ) )
    assert_equal 'Shift+Cmd+S', DesktopShortcut.to_s( shortcut( 'shift+cmd+s' ) )
    assert_equal 'Ctrl+Tab', DesktopShortcut.to_s( shortcut( 'Ctrl+Tab' ) )
    assert_equal 'F5', DesktopShortcut.to_s( shortcut( 'F5' ) )
    assert_equal 'Alt+Enter', DesktopShortcut.to_s( shortcut( 'Alt+Return' ) )
    assert_equal 'Cmd++', DesktopShortcut.to_s( shortcut( 'Cmd++' ) )
    assert_equal 'Cmd+,', DesktopShortcut.to_s( shortcut( 'Cmd+,' ) )
  end

  def test_shortcuts_that_cannot_be_used
    [ 'I', 'Shift+I', 'Cmd+', 'Cmd+Cmd+I', 'Hyper+I', 'Cmd+Foo', 'Cmd+F25', '+' ].each do |text|
      assert_nil shortcut( text ), text
    end
  end

  def test_a_bad_shortcut_warns_and_is_left_out
    load_gloo APP.sub( 'Cmd+H', 'Cmd+Nope' )
    warnings = capture_warnings { run_cmd 'tell d to start' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, "'Cmd+Nope' is not a shortcut"
    item = menus[ :menus ][ 0 ][ :items ][ 0 ]
    assert_nil item[ :shortcut ]
  end

  def test_wx_accelerators
    assert_equal 'Ctrl+I', DesktopBackend::WxMenus.accelerator( shortcut( 'Cmd+I' ) )
    assert_equal 'RawCtrl+Tab', DesktopBackend::WxMenus.accelerator( shortcut( 'Ctrl+Tab' ) )
    assert_equal 'Shift+Ctrl+S', DesktopBackend::WxMenus.accelerator( shortcut( 'Shift+Cmd+S' ) )
    assert_equal 'Alt+Back', DesktopBackend::WxMenus.accelerator( shortcut( 'Alt+Backspace' ) )
    assert_nil DesktopBackend::WxMenus.accelerator( nil )
  end


  # ---------------------------------------------------------------------
  #    The menus
  # ---------------------------------------------------------------------

  def test_the_menus_are_made_when_the_desktop_starts
    start_app
    assert_equal [ 'Main', 'Other' ], menus[ :menus ].map { |m| m[ :title ] }
    main = menus[ :menus ][ 0 ]
    assert_equal [ :item, :divider, :menu ], main[ :items ].map { |i| i[ :kind ] }
    hello = main[ :items ][ 0 ]
    assert_equal 'Hello', hello[ :label ]
    assert_equal 'Cmd+H', DesktopShortcut.to_s( hello[ :shortcut ] )
    assert_same obj( ITEM ), hello[ :owner ]
    assert_equal 'deep', main[ :items ][ 2 ][ :items ][ 0 ][ :label ]
    assert_equal 'Tester', menus[ :app_name ]
  end

  def test_the_standard_menus_are_on_by_default
    start_app
    %i[about quit edit_menu window_menu close].each { |m| assert menus[ m ], m }
  end

  def test_a_standard_menu_can_be_switched_off
    start_app APP.sub( "  menu_bar [menu_bar] :\n", "  menu_bar [menu_bar] :\n    include_edit_menu [bool] : false\n" )
    refute menus[ :edit_menu ]
    assert menus[ :window_menu ]
  end

  def test_no_menu_bar_means_the_standard_menus
    start_app "d [desktop] :\n"
    assert_equal [], menus[ :menus ]
    assert menus[ :edit_menu ]
  end

  def test_a_menu_bar_that_is_not_a_menu_bar_warns
    load_gloo "x [string] :\nd [desktop] :\n  menu_bar [alias] : x\n"
    warnings = capture_warnings { run_cmd 'tell d to start' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, "'x' is not a menu bar"
    assert_equal [], menus[ :menus ]
  end

  def test_an_item_that_is_not_a_menu_part_warns
    source = "d [desktop] :\n  menu_bar [menu_bar] :\n    items [can] :\n      m [menu] :\n        items [can] :\n          s [string] :\n"
    load_gloo source
    warnings = capture_warnings { run_cmd 'tell d to start' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, 'is not a menu, menu item or divider'
    assert_equal [], menus[ :menus ][ 0 ][ :items ]
  end

  def test_the_menus_follow_a_label
    start_app
    count = backend.menus_set
    run_cmd "put 'Hi there' into #{ITEM}.label"
    assert_equal count + 1, backend.menus_set
    assert_equal 'Hi there', menus[ :menus ][ 0 ][ :items ][ 0 ][ :label ]
  end

  def test_the_menus_follow_a_menu_through_an_alias
    start_app
    run_cmd "put 'Elsewhere' into other_menu.title"
    assert_equal 'Elsewhere', menus[ :menus ][ 1 ][ :title ]
  end

  def test_other_changes_do_not_remake_the_menus
    start_app
    count = backend.menus_set
    run_cmd "put 'x' into log"
    assert_equal count, backend.menus_set
  end


  # ---------------------------------------------------------------------
  #    Choosing
  # ---------------------------------------------------------------------

  def test_click_runs_do
    start_app
    run_cmd "tell #{ITEM} to click"
    run_cmd 'tell d.menu_bar.items.main.items.more.items.deep to click'
    assert_equal 'hello deep ', log
  end

  def test_click_when_not_running_is_an_error
    load_gloo
    errors = capture_errors { run_cmd "tell #{ITEM} to click" }
    assert_equal 1, errors.size
    assert_includes errors.first, "the desktop isn't running"
  end

  def test_disable_and_enable_an_item
    start_app
    run_cmd "tell #{ITEM} to disable"
    refute menus[ :menus ][ 0 ][ :items ][ 0 ][ :enabled ]
    errors = capture_errors { run_cmd "tell #{ITEM} to click" }
    assert_equal 1, errors.size
    assert_includes errors.first, 'it is disabled'
    run_cmd "tell #{ITEM} to enable"
    assert menus[ :menus ][ 0 ][ :items ][ 0 ][ :enabled ]
    run_cmd "tell #{ITEM} to click"
    assert_equal 'hello ', log
  end

  def test_an_item_in_a_disabled_menu_cannot_be_clicked
    start_app
    run_cmd 'tell d.menu_bar.items.main to disable'
    refute menus[ :menus ][ 0 ][ :enabled ]
    errors = capture_errors { run_cmd 'tell d.menu_bar.items.main.items.more.items.deep to click' }
    assert_equal 1, errors.size
    assert_equal '', log
  end

  def test_about_runs_on_about
    start_app APP.sub( "  name [string] : Tester\n", "  name [string] : Tester\n  on_about [script] :\n    put log + 'about ' into log\n" )
    backend.choose_about
    assert_equal 'about ', log
    assert_empty backend.abouts
  end

  def test_about_without_on_about_shows_the_name
    start_app
    backend.choose_about
    assert_equal [ 'Tester' ], backend.abouts
  end

  def test_quit_stops_the_desktop_and_closes_the_windows
    start_app
    run_cmd 'tell one to open'
    backend.choose_quit
    refute obj( 'd' ).loop_running?
    refute obj( 'one' ).open?
    assert_equal '', log
  end


  # ---------------------------------------------------------------------
  #    The front window
  # ---------------------------------------------------------------------

  def test_front_window_follows_the_windows
    start_app
    assert_equal '', front
    run_cmd 'tell one to open'
    assert_equal 'one', front
    run_cmd 'tell two to open'
    assert_equal 'two', front
    run_cmd 'tell one to open'
    assert_equal 'one', front
    run_cmd 'tell one to close'
    assert_equal 'two', front
    run_cmd 'tell two to close'
    assert_equal '', front
  end

  def test_scripts_act_on_the_front_window
    start_app
    run_cmd 'tell one to open'
    run_cmd 'tell two to open'
    run_cmd 'tell d.front_window to close'
    refute obj( 'two' ).open?
    assert obj( 'one' ).open?
    assert_same obj( 'one' ), obj( 'd' ).front_window
  end

end
