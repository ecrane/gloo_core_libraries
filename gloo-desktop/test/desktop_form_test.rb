# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# A panel with layout : form: each control's label, on the fake backend.
#
class DesktopFormTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    d [desktop] :
    data [can] :
      words [string] : From elsewhere
    w [window] :
      content [panel] :
        layout [string] : form
        elements [can] :
          user_name [field] :
          last_read_at [date_picker] :
            caption [string] : Last read
          favorite [checkbox] :
          notes [field] :
            multiline [bool] : true
            caption [alias] : data.words
          author [label] :
            caption [string] : Author
            text [string] : Jane Austen
          save [button] :
          more [panel] :
            elements [can] :
              inner [field] :
              polite [checkbox] :
  GLOO

  #
  # Start the app and open the window.
  #
  def open_app( source = APP )
    start_app source
    run_cmd 'tell w to open'
  end

  #
  # The form's labels, in order.
  #
  def labels
    return obj( 'w.content' ).view.row_labels
  end

  #
  # The labels' texts.
  #
  def texts
    return labels.map { |l| l.settings[ :text ] }
  end

  def test_the_form_layout_is_known
    warnings = capture_warnings { open_app }
    assert_empty warnings
    assert_equal 'form', obj( 'w.content' ).view.settings[ :layout ]
  end

  def test_each_element_has_a_label
    open_app
    assert_equal [ 'User name', 'Last read', 'Favorite', 'From elsewhere', 'Author', '', '' ], texts
  end

  def test_tall_controls_are_labelled_at_the_top
    open_app
    assert_equal [ false, false, false, true, false, false, true ], labels.map { |l| l.settings[ :tall ] }
  end

  def test_a_checkbox_has_its_text_on_the_left_only_in_a_form
    open_app
    assert_equal '', obj( 'w.content.elements.favorite' ).view.settings[ :text ]
    assert_equal 'Polite', obj( 'w.content.elements.more.elements.polite' ).view.settings[ :text ]
  end

  def test_no_labels_outside_a_form
    open_app
    assert_empty obj( 'w.content.elements.more' ).view.row_labels
    run_cmd 'tell w to close'
    run_cmd "put 'vertical' into w.content.layout"
    run_cmd 'tell w to open'
    assert_empty labels
  end

  def test_a_caption_change_shows
    open_app
    run_cmd "put 'Read on' into w.content.elements.last_read_at.caption"
    assert_equal 'Read on', texts[ 1 ]
  end

  def test_a_caption_follows_an_alias
    open_app
    run_cmd "put 'Remarks' into data.words"
    assert_equal 'Remarks', texts[ 3 ]
  end

  def test_a_label_hides_with_its_control
    open_app
    run_cmd 'tell w.content.elements.user_name to hide'
    refute labels.first.settings[ :visible ]
    run_cmd 'tell w.content.elements.user_name to show'
    assert labels.first.settings[ :visible ]
  end

  REQUIRED_APP = <<~GLOO.freeze
    d [desktop] :
    w [window] :
      content [panel] :
        layout [string] : form
        elements [can] :
          title [field] :
            required [bool] : true
          author [field] :
          page [panel] :
            caption [string] : Page
            layout [string] : horizontal
            elements [can] :
              number [field] :
                required [bool] : true
  GLOO

  def test_a_required_input_is_marked
    open_app REQUIRED_APP
    assert_equal [ 'Title *', 'Author', 'Page *' ], texts
  end

  def test_the_mark_goes_while_it_is_disabled
    open_app REQUIRED_APP
    run_cmd 'tell w.content.elements.title to disable'
    run_cmd 'tell w.content.elements.page.elements.number to disable'
    assert_equal [ 'Title', 'Author', 'Page' ], texts
    run_cmd 'tell w.content.elements.title to enable'
    assert_equal 'Title *', texts.first
  end

  def test_the_mark_follows_required
    open_app REQUIRED_APP
    run_cmd 'put false into w.content.elements.title.required'
    assert_equal 'Title', texts.first
  end

  def test_the_mark_is_not_in_the_message
    open_app REQUIRED_APP
    assert_equal 'Title is required.', obj( 'w.content.elements.title' ).missing_text
  end

end
