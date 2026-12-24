# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# Windows open where they were left (DesktopPlaces), on the fake
# backend. The config folder is a scratch one.
#
class DesktopPlacesTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    d [desktop] :
      code [string] : places
    windows [can] :
      info [window] :
        width [int] : 300
        height [int] : 200
        help [window] :
      plain [window] :
        remember_position [bool] : false
      fixed [window] :
        width [int] : 300
        height [int] : 200
        resizable [bool] : false
  GLOO

  MAIN = { x: 0, y: 25, width: 1440, height: 875 }.freeze
  LEFT = { x: -1000, y: 0, width: 1000, height: 800 }.freeze

  def setup
    super
    @dir = Dir.mktmpdir
    dir = @dir
    @engine.settings.define_singleton_method( :config_path ) { dir }
  end

  def teardown
    super
    FileUtils.remove_entry( @dir )
  end

  #
  # The file the places are kept in.
  #
  def places_file
    return File.join( @dir, 'places.windows.gloo' )
  end

  #
  # Open the window (by path), and return its view.
  #
  def open_window( path )
    run_cmd "tell #{path} to open"
    return obj( path ).view
  end

  #
  # Open the window, put it somewhere, and close it.
  #
  def leave_window( path, *place )
    open_window( path ).move_to( *place )
    run_cmd "tell #{path} to close"
  end

  #
  # A place.
  #
  def place( left, top, width, height )
    return { x: left, y: top, width: width, height: height }
  end

  #
  # The place on the displays.
  #
  def on_display( *place, displays: [ MAIN ] )
    return DesktopPlaces.on_display( place( *place ), displays )
  end


  # ---------------------------------------------------------------------
  #    Opening and closing
  # ---------------------------------------------------------------------

  def test_centred_the_first_time
    start_app
    assert_equal place( 570, 362, 300, 200 ), open_window( 'windows.info' ).place
  end

  def test_opens_where_it_was_left
    start_app
    leave_window 'windows.info', 100, 80, 500, 400
    assert_equal place( 100, 80, 500, 400 ), open_window( 'windows.info' ).place
  end

  def test_remembered_the_next_time_the_desktop_runs
    start_app
    open_window( 'windows.info' ).move_to( 100, 80, 500, 400 )
    run_cmd 'tell d to stop'
    assert File.exist?( places_file )

    run_cmd 'tell d to start'
    assert_equal place( 100, 80, 500, 400 ), open_window( 'windows.info' ).place
  end

  def test_a_window_inside_a_window_has_its_own_place
    start_app
    leave_window 'windows.info', 100, 80, 500, 400
    leave_window 'windows.info.help', 10, 60, 250, 150
    run_cmd 'tell d to stop'
    run_cmd 'tell d to start'
    assert_equal place( 100, 80, 500, 400 ), open_window( 'windows.info' ).place
    assert_equal place( 10, 60, 250, 150 ), open_window( 'windows.info.help' ).place
  end

  def test_remember_position_false_is_always_centred
    start_app
    centred = open_window( 'windows.plain' ).place
    run_cmd 'tell windows.plain to close'
    leave_window 'windows.plain', 1, 30, 500, 500
    assert_equal centred, open_window( 'windows.plain' ).place
    refute File.exist?( places_file )
  end

  def test_one_that_cannot_be_resized_keeps_its_size
    start_app
    leave_window 'windows.fixed', 100, 80, 500, 400
    assert_equal place( 100, 80, 300, 200 ), open_window( 'windows.fixed' ).place
  end

  def test_filling_the_screen_keeps_the_last_place
    start_app
    leave_window 'windows.info', 100, 80, 500, 400
    open_window( 'windows.info' ).fill_screen
    run_cmd 'tell windows.info to close'
    assert_equal place( 100, 80, 500, 400 ), open_window( 'windows.info' ).place
  end

  def test_no_code_remembers_nothing
    start_app APP.sub( "  code [string] : places\n", '' )
    centred = open_window( 'windows.info' ).place
    run_cmd 'tell windows.info to close'
    leave_window 'windows.info', 100, 80, 500, 400
    assert_equal centred, open_window( 'windows.info' ).place
    assert_empty Dir.children( @dir )
  end

  def test_off_screen_is_pulled_back_when_it_opens
    start_app
    leave_window 'windows.info', -3000, 100, 500, 400
    assert_equal place( 0, 100, 500, 400 ), open_window( 'windows.info' ).place
  end


  # ---------------------------------------------------------------------
  #    The file
  # ---------------------------------------------------------------------

  def test_the_file
    start_app
    leave_window 'windows.info', -10, 80, 500, 400
    assert_equal <<~GLOO, File.read( places_file )
      #{DesktopPlaces::HEADER.strip}
      windows [can] :
        info [can] :
          x [int] : -10
          y [int] : 80
          width [int] : 500
          height [int] : 400
    GLOO
  end

  def test_an_incomplete_place_is_skipped
    File.write( places_file, "windows [can] :\n  info [can] :\n    x [int] : 5\n    y [int] : 50\n    width [int] : 0\n" )
    start_app
    assert_equal place( 570, 362, 300, 200 ), open_window( 'windows.info' ).place
  end

  def test_a_file_that_cannot_be_written_warns_and_the_window_closes
    start_app
    view = open_window( 'windows.info' )
    Dir.mkdir( places_file )
    warnings = capture_warnings { view.close }
    assert_equal 1, warnings.size
    assert_includes warnings.first, 'The window positions were not saved in'
    refute obj( 'windows.info' ).open?
  end

  def test_in_test_mode_the_file_is_in_the_tmp_folder
    tmp = @engine.settings.tmp_path
    @engine.define_singleton_method( :mode ) { Gloo::App::Mode::TEST }
    assert_equal File.join( tmp, 'places.windows.gloo' ), DesktopPlaces.new( @engine, 'places' ).file
  end


  # ---------------------------------------------------------------------
  #    On a display
  # ---------------------------------------------------------------------

  def test_one_partly_off_the_edge_is_left_alone
    assert_equal place( 1300, 800, 500, 400 ), on_display( 1300, 800, 500, 400 )
  end

  def test_on_a_second_display_is_left_alone
    assert_equal place( -900, 50, 500, 400 ), on_display( -900, 50, 500, 400, displays: [ MAIN, LEFT ] )
  end

  def test_from_a_display_that_has_gone_it_goes_to_the_main_one
    assert_equal place( 0, 50, 500, 400 ), on_display( -900, 50, 500, 400 )
  end

  def test_one_with_its_title_bar_out_of_reach_goes_to_the_display_it_is_on
    assert_equal place( -900, 0, 500, 400 ), on_display( -900, -100, 500, 400, displays: [ MAIN, LEFT ] )
    assert_equal place( 940, 100, 500, 400 ), on_display( 1400, 100, 500, 400 )
  end

  def test_one_bigger_than_the_display_is_made_to_fit
    assert_equal place( 0, 25, 1440, 875 ), on_display( 10, 40, 2000, 1200 )
  end

  def test_with_no_displays_it_is_left_alone
    assert_equal place( 1, 2, 3, 4 ), on_display( 1, 2, 3, 4, displays: [] )
  end

end
