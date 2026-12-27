# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# Panels, text styles and images, and controls following their own
# settings while their window is open, on the fake backend.
#
class DesktopControlsTest < BaseEngineTest

  include DesktopTestHelpers

  # A window with a bit of everything. PICTURE is replaced with a real
  # file's path.
  APP = <<~GLOO.freeze
    log [text] :
    d [desktop] :
    styles [can] :
      title [can] :
        size [int] : 16
        weight [string] : bold
        italic [bool] : true
        underline [bool] : true
        color [string] : dark blue
        align [string] : center
    w [window] :
      title [string] : Controls
      content [panel] :
        elements [can] :
          name [label] :
            text [string] : Scriptorium
            style [alias] : styles.title
          tag [label] :
            text [string] : A long tagline
            wrap [bool] : true
            stretch [bool] : true
          pic [image] :
            path [string] : PICTURE
            width [int] : 120
            on_click [script] :
              put log + 'pic ' into log
          row [panel] :
            layout [string] : horizontal
            elements [can] :
              ok [button] :
                label [string] : OK
                on_click [script] :
                  put log + 'ok ' into log
  GLOO

  def setup
    super
    @dir = Dir.mktmpdir
    @picture = File.join( @dir, 'picture.jpeg' )
    File.write( @picture, 'not really a picture' )
  end

  def teardown
    FileUtils.remove_entry( @dir )
    super
  end

  #
  # The app, with the picture's path in it.
  #
  def app( source = APP )
    return source.sub( 'PICTURE', @picture )
  end

  #
  # Start the app and open the window.
  #
  def open_app( source = APP )
    start_app app( source )
    run_cmd 'tell w to open'
  end

  #
  # A control's view, by its path under the window's content elements.
  #
  def control( path )
    return obj( "w.content.elements.#{path}" ).view
  end

  #
  # The content panel's view.
  #
  def content
    return obj( 'w.content' ).view
  end

  #
  # What the scripts noted.
  #
  def log
    return obj( 'log' ).value
  end


  # ---------------------------------------------------------------------
  #    The types
  # ---------------------------------------------------------------------

  def test_image_type
    assert_equal 'image', DesktopImage.typename
    assert_equal 'img', DesktopImage.short_typename
    %w[image img].each { |name| assert @dic.find_obj( name ), name }
    assert_equal 'image', DesktopImage.doc_data[ :name ]
  end

  def test_messages
    assert_empty %w[hide show enable disable] - DesktopPanel.messages
    assert_empty %w[click enable disable] - DesktopButton.messages
    assert_includes DesktopImage.messages, 'click'
  end

  def test_image_default_children
    run_cmd 'create i as image'
    %w[path fit on_click].each { |child| assert obj( "i.#{child}" ), child }
    assert_equal 'contain', obj( 'i.fit' ).value
  end


  # ---------------------------------------------------------------------
  #    Panels
  # ---------------------------------------------------------------------

  def test_panel_defaults
    open_app
    settings = content.settings
    assert_equal 'vertical', settings[ :layout ]
    assert_equal DesktopPanel::DEFAULT_SPACING, settings[ :spacing ]
    assert_equal DesktopPanel::DEFAULT_CONTENT_PADDING, settings[ :padding ]
    assert_equal 'left', settings[ :align ]
    assert_equal 'top', settings[ :valign ]
    refute settings[ :frame ]
    assert settings[ :visible ]
    assert settings[ :enabled ]
    refute settings[ :stretch ]
  end

  def test_a_nested_panel_has_no_padding
    open_app
    assert_equal DesktopPanel::DEFAULT_PADDING, control( 'row' ).settings[ :padding ]
    assert_equal 'horizontal', control( 'row' ).settings[ :layout ]
  end

  def test_panel_settings
    source = <<~GLOO
      d [desktop] :
      w [window] :
        content [panel] :
          layout [string] : horizontal
          spacing [int] : 4
          padding [int] : 20
          align [string] : center
          valign [string] : bottom
          frame [bool] : true
          title [string] : Things
    GLOO
    open_app source
    expected = { layout: 'horizontal', spacing: 4, padding: 20, align: 'center', valign: 'bottom',
                 frame: true, title: 'Things', visible: true, enabled: true, stretch: false }
    assert_equal expected, content.settings
  end

  def test_an_unknown_align_warns_and_uses_left
    source = "d [desktop] :\nw [window] :\n  content [panel] :\n    align [string] : middle\n"
    start_app source
    warnings = capture_warnings { run_cmd 'tell w to open' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, "'middle' is not a align"
    assert_equal 'left', content.settings[ :align ]
  end

  def test_a_negative_spacing_uses_the_default
    open_app "d [desktop] :\nw [window] :\n  content [panel] :\n    spacing [int] : -3\n"
    assert_equal DesktopPanel::DEFAULT_SPACING, content.settings[ :spacing ]
  end

  def test_stretch_on_any_control
    open_app
    assert control( 'tag' ).settings[ :stretch ]
    refute control( 'name' ).settings[ :stretch ]
  end

  def test_hide_and_show_while_open
    open_app
    run_cmd 'tell w.content.elements.row to hide'
    refute control( 'row' ).settings[ :visible ]
    assert_equal false, obj( 'w.content.elements.row.visible' ).value
    run_cmd 'tell w.content.elements.row to show'
    assert control( 'row' ).settings[ :visible ]
    assert_equal 2, control( 'row' ).updates
  end

  def test_disable_before_open
    start_app app
    run_cmd 'tell w.content.elements.row to disable'
    run_cmd 'tell w to open'
    refute control( 'row' ).settings[ :enabled ]
  end

  def test_hide_when_closed_sets_it_for_next_time
    start_app app
    run_cmd 'tell w.content to hide'
    assert_equal false, obj( 'w.content.visible' ).value
  end


  # ---------------------------------------------------------------------
  #    Text styles
  # ---------------------------------------------------------------------

  def test_a_style_is_passed_to_the_view
    open_app
    expected = { size: 16, weight: 'bold', italic: true, underline: true, color: 'dark blue', align: 'center' }
    assert_equal expected, control( 'name' ).settings[ :style ]
  end

  def test_a_style_can_name_a_font
    start_app
    run_cmd 'create plain as can'
    run_cmd 'create plain.font as string : "Georgia"'
    run_cmd 'create holder as can'
    run_cmd 'create holder.style as alias : plain'
    assert_equal( { font: 'Georgia' }, DesktopStyle.for( @engine, obj( 'holder' ) ) )
  end

  def test_a_style_can_take_off_the_underline
    start_app
    run_cmd 'create plain as can'
    run_cmd 'create plain.underline as bool : false'
    run_cmd 'create plain.size as int : 12'
    run_cmd 'create holder as can'
    run_cmd 'create holder.style as alias : plain'
    assert_equal( { size: 12, underline: false }, DesktopStyle.for( @engine, obj( 'holder' ) ) )
  end

  def test_no_style_is_plain_text
    open_app
    assert_equal( {}, control( 'tag' ).settings[ :style ] )
  end

  def test_a_style_that_is_not_a_container_warns
    source = "d [desktop] :\nplain [string] : x\nw [window] :\n  content [panel] :\n    elements [can] :\n" \
             "      l [label] :\n        style [alias] : plain\n"
    start_app source
    warnings = capture_warnings { run_cmd 'tell w to open' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, 'its style is not a container'
    assert_equal( {}, control( 'l' ).settings[ :style ] )
  end

  def test_bad_style_settings_warn_and_are_left_out
    source = <<~GLOO
      d [desktop] :
      s [can] :
        weight [string] : chunky
        color [string] : #12345
        size [int] : 14
      w [window] :
        content [panel] :
          elements [can] :
            l [label] :
              style [alias] : s
    GLOO
    start_app source
    warnings = capture_warnings { run_cmd 'tell w to open' }
    assert_equal 2, warnings.size
    assert_includes warnings[ 0 ], "'chunky' is not a weight"
    assert_includes warnings[ 1 ], "'#12345' is not a color"
    assert_equal( { size: 14 }, control( 'l' ).settings[ :style ] )
  end

  def test_a_hex_color
    source = "d [desktop] :\ns [can] :\n  color [string] : #336699\nw [window] :\n  content [panel] :\n" \
             "    elements [can] :\n      b [button] :\n        style [alias] : s\n"
    open_app source
    assert_equal( { color: '#336699' }, control( 'b' ).settings[ :style ] )
  end


  # ---------------------------------------------------------------------
  #    Labels
  # ---------------------------------------------------------------------

  def test_label_wrap
    open_app
    assert control( 'tag' ).settings[ :wrap ]
    refute control( 'name' ).settings[ :wrap ]
  end

  def test_a_label_follows_its_text_while_open
    open_app
    run_cmd "put 'Changed' into w.content.elements.tag.text"
    assert_equal 'Changed', control( 'tag' ).settings[ :text ]
    assert_equal 1, control( 'tag' ).updates
  end

  def test_other_changes_are_not_followed
    open_app
    run_cmd "put 'x' into log"
    run_cmd "put 'Things' into styles.title.weight"
    assert_equal 0, control( 'name' ).updates
  end

  def test_a_closed_window_does_not_follow
    open_app
    view = control( 'tag' )
    run_cmd 'tell w to close'
    run_cmd "put 'Changed' into w.content.elements.tag.text"
    assert_equal 0, view.updates
    assert_equal 'A long tagline', view.settings[ :text ]
  end

  def test_reopened_window_follows_again
    open_app
    run_cmd 'tell w to close'
    run_cmd 'tell w to open'
    run_cmd "put 'Again' into w.content.elements.tag.text"
    assert_equal 'Again', control( 'tag' ).settings[ :text ]
  end

  def test_the_window_follows_its_title
    open_app
    run_cmd "put 'New title' into w.title"
    assert_equal 'New title', obj( 'w' ).view.settings[ :title ]
  end


  # ---------------------------------------------------------------------
  #    Buttons
  # ---------------------------------------------------------------------

  def test_a_button_follows_its_label
    open_app
    run_cmd "put 'Okay' into w.content.elements.row.elements.ok.label"
    assert_equal 'Okay', obj( 'w.content.elements.row.elements.ok' ).view.settings[ :label ]
  end

  def test_disable_and_enable_a_button
    open_app
    button = 'w.content.elements.row.elements.ok'
    run_cmd "tell #{button} to disable"
    refute obj( button ).view.settings[ :enabled ]
    errors = capture_errors { run_cmd "tell #{button} to click" }
    assert_equal 1, errors.size
    assert_includes errors.first, 'it is disabled'
    run_cmd "tell #{button} to enable"
    run_cmd "tell #{button} to click"
    assert_equal 'ok ', log
  end

  def test_a_button_in_a_disabled_panel_cannot_be_clicked
    open_app
    run_cmd 'tell w.content.elements.row to disable'
    errors = capture_errors { run_cmd 'tell w.content.elements.row.elements.ok to click' }
    assert_equal 1, errors.size
    assert_includes errors.first, 'it is disabled'
    assert_equal '', log
  end


  # ---------------------------------------------------------------------
  #    Images
  # ---------------------------------------------------------------------

  def test_image_settings
    open_app
    settings = control( 'pic' ).settings
    assert_equal @picture, settings[ :path ]
    assert_equal 120, settings[ :width ]
    assert_nil settings[ :height ]
    assert_equal 'contain', settings[ :fit ]
    assert settings[ :clickable ]
  end

  def test_a_missing_picture_warns_and_shows_nothing
    source = APP.sub( 'PICTURE', File.join( @dir, 'none.jpeg' ) )
    start_app source
    warnings = capture_warnings { run_cmd 'tell w to open' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, 'Could not show w.content.elements.pic'
    assert_includes warnings.first, 'none.jpeg'
    assert_nil control( 'pic' ).settings[ :path ]
  end

  def test_an_unknown_fit_warns_and_uses_contain
    source = "d [desktop] :\nw [window] :\n  content [panel] :\n    elements [can] :\n      i [image] :\n        fit [string] : squash\n"
    start_app source
    warnings = capture_warnings { run_cmd 'tell w to open' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, "'squash' is not a fit"
    assert_equal 'contain', control( 'i' ).settings[ :fit ]
    refute control( 'i' ).settings[ :clickable ]
  end

  def test_click_an_image
    open_app
    run_cmd 'tell w.content.elements.pic to click'
    assert_equal 'pic ', log
  end

  def test_click_an_image_when_closed_is_an_error
    start_app app
    errors = capture_errors { run_cmd 'tell w.content.elements.pic to click' }
    assert_equal 1, errors.size
    assert_includes errors.first, "its window isn't open"
  end

  def test_an_image_follows_its_path
    open_app
    other = File.join( @dir, 'other.png' )
    File.write( other, 'x' )
    run_cmd "put '#{other}' into w.content.elements.pic.path"
    assert_equal other, control( 'pic' ).settings[ :path ]
    assert_equal 1, control( 'pic' ).updates
  end

  def test_an_image_on_click_can_change_its_own_path
    source = APP.sub( "put log + 'pic ' into log", "put '#{@picture}' into ^.path" )
    open_app source
    run_cmd "put '' into w.content.elements.pic.path"
    run_cmd 'tell w.content.elements.pic to click'
    assert_equal @picture, control( 'pic' ).settings[ :path ]
  end

end
