# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# Every control can be hidden and shown (visible, tell … to hide /
# show), on the fake backend.
#
class DesktopVisibleTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    log [text] :
    d [desktop] :
    w [window] :
      content [panel] :
        elements [can] :
          note [label] :
            text [string] : Hello
          ok [button] :
            on_click [script] :
              put log + 'ok ' into log
          pic [image] :
            on_click [script] :
              put log + 'pic ' into log
          site [link] :
            url [string] : https://www.ruby-lang.org
          row [panel] :
            elements [can] :
              inner [button] :
                on_click [script] :
                  put log + 'inner ' into log
  GLOO

  CONTROLS = %w[note ok pic site row].freeze

  #
  # Start the app and open the window.
  #
  def open_app( source = APP )
    start_app source
    run_cmd 'tell w to open'
  end

  #
  # A control by its name in the window's content elements.
  #
  def element( name )
    return obj( "w.content.elements.#{name}" )
  end

  #
  # What the scripts noted.
  #
  def log
    return obj( 'log' ).value
  end


  # ---------------------------------------------------------------------
  #    Every control
  # ---------------------------------------------------------------------

  def test_every_control_hides_and_shows
    [ DesktopPanel, DesktopLabel, DesktopButton, DesktopImage, DesktopLink ].each do |type|
      assert_empty %w[hide show] - type.messages, type.typename
    end
  end

  def test_controls_are_visible_by_default
    open_app
    CONTROLS.each { |name| assert element( name ).view.settings[ :visible ], name }
  end

  def test_hide_while_open
    open_app
    CONTROLS.each do |name|
      run_cmd "tell w.content.elements.#{name} to hide"
      assert_equal false, element( name ).find_child_value( 'visible' ), name
      refute element( name ).view.settings[ :visible ], name
      assert_equal 1, element( name ).view.updates, name
    end
  end

  def test_show_again
    open_app
    run_cmd 'tell w.content.elements.note to hide'
    run_cmd 'tell w.content.elements.note to show'
    assert element( 'note' ).view.settings[ :visible ]
  end

  def test_put_into_visible_is_followed
    source = APP.sub( "text [string] : Hello\n", "text [string] : Hello\n        visible [bool] : true\n" )
    open_app source
    run_cmd 'put false into w.content.elements.note.visible'
    refute element( 'note' ).view.settings[ :visible ]
  end

  def test_hidden_before_open
    start_app
    run_cmd 'tell w.content.elements.site to hide'
    run_cmd 'tell w to open'
    refute element( 'site' ).view.settings[ :visible ]
  end


  # ---------------------------------------------------------------------
  #    Clicking something hidden
  # ---------------------------------------------------------------------

  def test_a_hidden_control_cannot_be_clicked
    open_app
    %w[ok pic site].each do |name|
      run_cmd "tell w.content.elements.#{name} to hide"
      errors = capture_errors { run_cmd "tell w.content.elements.#{name} to click" }
      assert_equal 1, errors.size, name
      assert_includes errors.first, "Could not click w.content.elements.#{name}: it is hidden.", name
    end
    assert_equal '', log
    assert_empty DesktopApp.running( @engine ).backend.opened_urls
  end

  def test_a_button_in_a_hidden_panel_cannot_be_clicked
    open_app
    run_cmd 'tell w.content.elements.row to hide'
    errors = capture_errors { run_cmd 'tell w.content.elements.row.elements.inner to click' }
    assert_equal 1, errors.size
    assert_includes errors.first, 'it is hidden'
    run_cmd 'tell w.content.elements.row to show'
    run_cmd 'tell w.content.elements.row.elements.inner to click'
    assert_equal 'inner ', log
  end

end
