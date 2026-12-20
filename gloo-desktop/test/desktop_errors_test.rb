# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# DesktopErrors: a desktop message that can't be done reports the error
# and sets it to false. The gloo tests (errors.test.gloo) check each
# message a script can make fail.
#
class DesktopErrorsTest < BaseEngineTest

  include DesktopTestHelpers

  APP = <<~GLOO.freeze
    d [desktop] :
    w [window] :
      content [panel] :
        elements [can] :
          go [button] :
            label [string] : Go
  GLOO

  def test_failed_reports_the_error_and_it_is_false
    start_app
    run_cmd 'eval true'
    button = obj( 'w.content.elements.go' )
    errors = capture_errors { assert_equal false, button.failed( 'Could not do it: a reason.' ) }
    assert_equal [ 'Could not do it: a reason.' ], errors
    assert_equal false, @engine.heap.it.value
  end

  def test_a_failed_click_is_false_and_names_why
    start_app
    run_cmd 'eval true'
    errors = capture_errors { run_cmd 'tell w.content.elements.go to click' }
    assert_equal 1, errors.size
    assert_includes errors.first, "its window isn't open"
    assert_equal false, @engine.heap.it.value
  end

  def test_a_click_that_works_leaves_it_alone
    start_app
    run_cmd 'tell w to open'
    run_cmd 'eval true'
    errors = capture_errors { run_cmd 'tell w.content.elements.go to click' }
    assert_empty errors
    assert_equal true, @engine.heap.it.value
  end

  def test_every_desktop_class_that_reports_errors_includes_it
    [ DesktopApp, DesktopWindow, DesktopButton, DesktopImage, DesktopLink,
      DesktopMenuItem, DesktopTableView ].each do |cls|
      assert_includes cls.ancestors, DesktopErrors, cls.name
    end
  end

end
