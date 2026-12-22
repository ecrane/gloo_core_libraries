# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# The [checkbox]: its value both ways, its text, its events, and click,
# on the fake backend. What it shares with [field] is tested there.
#
class DesktopCheckboxTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    log [string] :
    d [desktop] :
    data [can] :
      backups [bool] : true
    w [window] :
      content [panel] :
        elements [can] :
          is_favorite [checkbox] :
            value [bool] : false
            on_change [script] :
              put log + 'change ' into log
          echo [label] :
            text [alias] : w.content.elements.is_favorite.value
          linked [checkbox] :
            caption [string] : Back up every day
            value [alias] : data.backups
          bare [checkbox] :
  GLOO

  #
  # Start the app and open the window.
  #
  def open_app( source = APP )
    start_app source
    run_cmd 'tell w to open'
  end

  #
  # A control in the window, by name.
  #
  def control( name )
    return obj( "w.content.elements.#{name}" )
  end

  #
  # Send a control a message.
  #
  def tell( name, msg )
    run_cmd "tell w.content.elements.#{name} to #{msg}"
  end

  #
  # Is the checkbox ticked on screen?
  #
  def checked( name )
    return control( name ).view.settings[ :checked ]
  end

  def test_the_typename
    assert_equal 'checkbox', DesktopCheckbox.typename
    assert_equal 'chk', DesktopCheckbox.short_typename
  end

  def test_messages
    %w[click focus enable disable hide show].each do |msg|
      assert_includes DesktopCheckbox.messages, msg
    end
  end

  def test_doc_data
    assert_equal 'checkbox', DesktopCheckbox.doc_data[ :name ]
  end

  def test_created_with_a_false_value
    run_cmd 'create c as checkbox'
    assert_equal false, obj( 'c' ).find_child_value( 'value' )
  end

  def test_shows_its_value
    open_app
    assert_equal :checkbox, control( 'linked' ).view.kind
    assert_equal false, checked( 'is_favorite' )
    assert_equal true, checked( 'linked' )
    assert_equal false, checked( 'bare' )
  end

  def test_its_text_is_its_caption_or_its_readable_name
    open_app
    assert_equal 'Back up every day', control( 'linked' ).view.settings[ :text ]
    assert_equal 'Is favorite', control( 'is_favorite' ).view.settings[ :text ]
  end

  def test_a_caption_change_shows
    open_app
    run_cmd "put 'Back up weekly' into w.content.elements.linked.caption"
    assert_equal 'Back up weekly', control( 'linked' ).view.settings[ :text ]
  end

  def test_a_put_shows_without_on_change
    open_app
    run_cmd 'put true into w.content.elements.is_favorite.value'
    assert_equal true, checked( 'is_favorite' )
    assert_equal '', obj( 'log' ).value
  end

  def test_a_click_ticks_and_unticks
    open_app
    tell 'is_favorite', 'click'
    assert_equal true, control( 'is_favorite' ).find_child_value( 'value' )
    assert_equal 'true', control( 'echo' ).view.settings[ :text ]
    assert_equal 0, control( 'is_favorite' ).view.updates
    tell 'is_favorite', 'click'
    assert_equal false, control( 'is_favorite' ).find_child_value( 'value' )
    assert_equal 'change change', obj( 'log' ).value.strip
  end

  def test_a_put_after_a_click_shows
    open_app
    tell 'is_favorite', 'click'
    run_cmd 'put false into w.content.elements.is_favorite.value'
    assert_equal false, checked( 'is_favorite' )
  end

  def test_a_click_writes_through_an_alias
    open_app
    tell 'linked', 'click'
    assert_equal false, obj( 'data.backups' ).value
    run_cmd 'put true into data.backups'
    assert_equal true, checked( 'linked' )
  end

  def test_a_click_with_no_value_child_makes_a_boolean
    open_app
    tell 'bare', 'click'
    assert_equal true, control( 'bare' ).find_child_value( 'value' )
  end

  def test_clicking_when_a_person_could_not_is_an_error
    start_app
    tell 'bare', 'click'
    assert_match( /Could not click .*bare: its window isn't open/, @engine.heap.error.value )
    run_cmd 'tell w to open'
    tell 'bare', 'disable'
    tell 'bare', 'click'
    assert_match( /Could not click .*bare: it is disabled/, @engine.heap.error.value )
    assert_equal false, @engine.heap.it.value
    assert_equal false, checked( 'bare' )
  end

end
