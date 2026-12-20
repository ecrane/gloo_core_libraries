# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# Link-look buttons and links to the web, on the fake backend.
#
class DesktopLinksTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    log [text] :
    d [desktop] :
    styles [can] :
      link [can] :
        align [string] : right
        color [string] : dark green
    w [window] :
      title [string] : Links
      content [panel] :
        elements [can] :
          book [button] :
            label [string] : Kairos Rule
            look [string] : link
            style [alias] : styles.link
            on_click [script] :
              put log + 'book ' into log
          plain [button] :
            label [string] : Next
          site [link] :
            text [string] : Ruby
            url [string] : https://www.ruby-lang.org
            style [alias] : styles.link
          bare [link] :
            url [string] : https://example.com
          empty [link] :
  GLOO

  #
  # Start the app and open the window.
  #
  def open_app( source = APP )
    start_app source
    run_cmd 'tell w to open'
  end

  #
  # A control's view, by its name in the window's content elements.
  #
  def control( name )
    return obj( "w.content.elements.#{name}" ).view
  end

  #
  # The web pages the fake backend opened.
  #
  def opened
    return DesktopApp.running( @engine ).backend.opened_urls
  end

  #
  # What the scripts noted.
  #
  def log
    return obj( 'log' ).value
  end


  # ---------------------------------------------------------------------
  #    The link type
  # ---------------------------------------------------------------------

  def test_link_type
    assert_equal 'link', DesktopLink.typename
    assert @dic.find_obj( 'link' )
    assert_equal 'link', DesktopLink.doc_data[ :name ]
    assert_includes DesktopLink.messages, 'click'
  end

  def test_link_default_children
    run_cmd 'create l as link'
    %w[text url].each { |child| assert obj( "l.#{child}" ), child }
    refute obj( 'l' ).find_child( 'on_click' )
  end


  # ---------------------------------------------------------------------
  #    A button's look
  # ---------------------------------------------------------------------

  def test_a_button_looks_like_a_button_by_default
    open_app
    assert_equal :button, control( 'plain' ).kind
    assert_equal 'button', control( 'plain' ).settings[ :look ]
  end

  def test_a_link_look_button
    open_app
    settings = control( 'book' ).settings
    assert_equal 'link', settings[ :look ]
    assert_equal 'Kairos Rule', settings[ :label ]
    assert_equal 'right', settings[ :style ][ :align ]
    assert_equal 'dark green', settings[ :style ][ :color ]
  end

  def test_a_link_look_button_runs_on_click
    open_app
    run_cmd 'tell w.content.elements.book to click'
    assert_equal 'book ', log
    assert_empty opened
  end

  def test_a_link_look_button_follows_its_label
    open_app
    run_cmd "put 'Rule of Life' into w.content.elements.book.label"
    assert_equal 'Rule of Life', control( 'book' ).settings[ :label ]
  end

  def test_a_disabled_link_look_button_cannot_be_clicked
    open_app
    run_cmd 'tell w.content.elements.book to disable'
    errors = capture_errors { run_cmd 'tell w.content.elements.book to click' }
    assert_equal 1, errors.size
    assert_includes errors.first, 'it is disabled'
    assert_equal '', log
  end

  def test_an_unknown_look_warns_and_uses_button
    source = APP.sub( 'look [string] : link', 'look [string] : fancy' )
    start_app source
    warnings = capture_warnings { run_cmd 'tell w to open' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, "'fancy' is not a look"
    assert_equal 'button', control( 'book' ).settings[ :look ]
  end


  # ---------------------------------------------------------------------
  #    Links
  # ---------------------------------------------------------------------

  def test_link_settings
    open_app
    settings = control( 'site' ).settings
    assert_equal :link, control( 'site' ).kind
    assert_equal 'Ruby', settings[ :text ]
    assert_equal 'https://www.ruby-lang.org', settings[ :url ]
    assert_equal 'right', settings[ :style ][ :align ]
  end

  def test_a_link_with_no_text_shows_its_url
    open_app
    assert_equal 'https://example.com', control( 'bare' ).settings[ :text ]
  end

  def test_click_a_link_opens_its_url
    open_app
    run_cmd 'tell w.content.elements.site to click'
    assert_equal [ 'https://www.ruby-lang.org' ], opened
  end

  def test_a_link_with_no_url_is_an_error
    open_app
    errors = capture_errors { run_cmd 'tell w.content.elements.empty to click' }
    assert_equal 1, errors.size
    assert_includes errors.first, 'Could not open w.content.elements.empty: it has no url.'
    assert_empty opened
  end

  def test_click_a_link_when_closed_is_an_error
    start_app
    errors = capture_errors { run_cmd 'tell w.content.elements.site to click' }
    assert_equal 1, errors.size
    assert_includes errors.first, "its window isn't open"
  end

  def test_a_link_the_browser_could_not_open_is_an_error
    open_app
    backend = DesktopApp.running( @engine ).backend
    def backend.open_url( _url ) = false
    run_cmd 'eval true'
    errors = capture_errors { run_cmd 'tell w.content.elements.site to click' }
    assert_equal 1, errors.size
    assert_equal false, @engine.heap.it.value
    assert_includes errors.first, "the browser didn't open 'https://www.ruby-lang.org'"
  end

  def test_a_link_follows_its_text_and_url
    open_app
    run_cmd "put 'Ruby docs' into w.content.elements.site.text"
    run_cmd "put 'https://docs.ruby-lang.org' into w.content.elements.site.url"
    assert_equal 'Ruby docs', control( 'site' ).settings[ :text ]
    assert_equal 'https://docs.ruby-lang.org', control( 'site' ).settings[ :url ]
    assert_equal 2, control( 'site' ).updates
    run_cmd 'tell w.content.elements.site to click'
    assert_equal [ 'https://docs.ruby-lang.org' ], opened
  end

end
