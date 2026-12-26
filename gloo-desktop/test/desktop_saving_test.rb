# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# Documents with changes, on the fake backend: dirty, save, revert,
# validation, and the questions on closing and stopping.
#
class DesktopSavingTest < BaseEngineTest

  include DesktopTestHelpers

  # A note, saved to nowhere but the log. The title decides what goes
  # wrong.
  APP = <<~GLOO.freeze
    log [text] :
    names [array] :
      Ann
      Bob
    d [desktop] :
    plain [window] :
    note [document] :
      params [can] :
        id [string] :
      data [can] :
        title [string] :
        done [bool] :
        count [int] :
        when [date] :
        tags [array] :
        rows [can] :
          a [can] :
            text [string] : first
      total [int] :
      on_read [script] :
        put 'Note ' + ^.params.id into ^.data.title
        tell ^.data.tags to add 'Ann'
      on_validate [script] :
        if ^.data.title = 'refused' then return 'Pick another title.'
        if ^.data.title = 'no' then return false
        if ^.data.title = 'broken check' then put 1 into no.such.check
        if ^.data.title = 'yes' then return true
        eval 'left in it'
      on_write [script] :
        if ^.data.title = 'fails' then put 1 into no.such.file
        put log + 'wrote(' + ^.data.title + ') ' into log
      window [window] :
        title [string] : Untitled
        bind_title [string] : title
        on_closed [script] :
          put log + 'closed ' into log
        content [panel] :
          elements [can] :
            title [field] :
              bind [string] : title
              required [bool] : true
            done [checkbox] :
              bind [string] : done
              required [bool] : true
            count [field] :
              bind [string] : count
            when [date_picker] :
              bind [string] : when
              caption [string] : Due date
              allow_blank [bool] : false
            tags [picker] :
              bind [string] : tags
              options [alias] : names
              multiple [bool] : true
              required [bool] : true
            rows [table_view] :
              bind [string] : rows
              headers [can] :
                text : Text
            total [label] :
              text [alias] : ^[document].total
  GLOO

  def setup
    super
    start_app
  end

  #
  # Open a note, and give its copy.
  #
  def open_note( id = '1' )
    run_cmd "tell note to open '#{id}'"
    return obj( 'note' ).open_copies.last
  end

  #
  # A control in the note's window.
  #
  def control( note, name )
    return obj( "#{note.pn}.window.content.elements.#{name}" )
  end

  #
  # Open a note and type a title in it.
  #
  def changed_note( title = 'Changed', id = '1' )
    note = open_note( id )
    control( note, 'title' ).view.type( title )
    return note
  end

  #
  # The fake backend.
  #
  def backend
    return obj( 'd' ).backend
  end

  #
  # What the scripts noted.
  #
  def log
    return obj( 'log' ).value.to_s
  end

  #
  # A value in the note's data.
  #
  def data( note, name )
    return note.find_child( 'data' ).find_child( name )
  end


  # ---------------------------------------------------------------------
  #    dirty?
  # ---------------------------------------------------------------------

  def test_not_changed_when_it_opens
    # The date picker made its blank date today: not a change.
    note = open_note
    refute note.changed?
    refute_empty data( note, 'when' ).value.to_s
    run_cmd "check #{note.pn} for dirty?"
    assert_equal false, @engine.heap.it.value
  end

  def test_typing_changes_it_and_putting_it_back_does_not
    note = changed_note
    run_cmd "check #{note.pn} for dirty?"
    assert_equal true, @engine.heap.it.value
    assert note.window.view.settings[ :modified ]
    control( note, 'title' ).view.type( 'Note 1' )
    refute note.changed?
    refute note.window.view.settings[ :modified ]
  end

  def test_ticking_and_unticking_is_not_a_change
    note = open_note
    control( note, 'done' ).view.click
    assert note.changed?
    control( note, 'done' ).view.click
    refute note.changed?
  end

  def test_a_script_changes_it
    note = open_note
    run_cmd "put 'New' into #{note.pn}.data.title"
    assert note.window.view.settings[ :modified ]
  end

  def test_a_list_and_a_row_count
    note = open_note
    run_cmd "tell #{note.pn}.data.tags to add 'Bob'"
    assert note.changed?
    run_cmd "tell #{note.pn} to revert"
    refute note.changed?
    run_cmd "put 'other' into #{note.pn}.data.rows.a.text"
    assert note.changed?
  end

  def test_what_is_beside_data_does_not_count
    note = open_note
    run_cmd "put 5 into #{note.pn}.total"
    assert_equal '5', control( note, 'total' ).view.settings[ :text ]
    refute note.changed?
  end

  def test_a_beat_notices_what_was_not_announced
    note = open_note
    run_cmd "tell #{note.pn}.data.rows to delete_children"
    backend.beat
    assert note.window.view.settings[ :modified ]
  end

  def test_only_its_own_changes_count
    note = open_note( '1' )
    changed_note( 'Other', '2' )
    refute note.changed?
  end


  # ---------------------------------------------------------------------
  #    Saving
  # ---------------------------------------------------------------------

  def test_save
    note = changed_note
    run_cmd "tell #{note.pn} to save"
    assert_equal true, @engine.heap.it.value
    assert_equal 'wrote(Changed) ', log
    refute note.changed?
    refute note.window.view.settings[ :modified ]
  end

  def test_required_inputs
    note = changed_note( '' )
    data( note, 'tags' ).delete_children
    control( note, 'when' ).setting_changed( 'value' )
    run_cmd "tell #{note.pn} to save"
    assert_equal false, @engine.heap.it.value
    assert_equal [ [ 'Could not save Untitled', "Title is required.\nTags is required." ] ], backend.messages
    assert_equal '', log
    assert note.changed?
    refute @engine.error?
  end

  def test_a_hidden_required_input_is_not_missed
    note = changed_note( '' )
    run_cmd "tell #{control( note, 'title' ).pn} to hide"
    run_cmd "tell #{note.pn} to save"
    assert_equal true, @engine.heap.it.value
  end

  def test_on_validate_returns_what_is_wrong
    note = changed_note( 'refused' )
    run_cmd "tell #{note.pn} to save"
    assert_equal [ 'Could not save refused', 'Pick another title.' ], backend.messages.last
    assert_equal '', log
    assert note.changed?
    refute @engine.error?
  end

  def test_on_validate_returning_false_or_true
    note = changed_note( 'no' )
    run_cmd "tell #{note.pn} to save"
    assert_equal "It isn't valid.", backend.messages.last.last
    control( note, 'title' ).view.type( 'yes' )
    run_cmd "tell #{note.pn} to save"
    assert_equal 'wrote(yes) ', log
  end

  def test_an_error_in_on_validate_is_a_failed_save
    note = changed_note( 'broken check' )
    run_cmd "tell #{note.pn} to save"
    assert_match( /no\.such\.check/, backend.messages.last.last )
    assert_equal '', log
    assert note.changed?
  end

  def test_an_error_in_on_write_is_a_failed_save
    note = changed_note( 'fails' )
    run_cmd "tell #{note.pn} to save"
    assert_equal false, @engine.heap.it.value
    title, text = backend.messages.last
    assert_equal 'Could not save fails', title
    assert_match( /no\.such\.file/, text )
    assert note.changed?
    assert note.window.open?
  end

  def test_only_an_open_document_can_be_saved_or_reverted
    run_cmd 'tell note to save'
    assert_equal "Could not save note: it isn't an open document.", @engine.heap.error.value
    run_cmd 'tell note to revert'
    assert_equal "Could not revert note: it isn't an open document.", @engine.heap.error.value
  end


  # ---------------------------------------------------------------------
  #    Reverting
  # ---------------------------------------------------------------------

  def test_revert_puts_everything_back
    note = changed_note
    data( note, 'count' ).set_value( 7 )
    run_cmd "tell #{control( note, 'tags' ).pn} to pick 'Bob' 'Ann'"
    run_cmd "create #{note.pn}.data.rows.b as can"
    run_cmd "put 'other' into #{note.pn}.data.rows.a.text"
    run_cmd "tell #{note.pn} to revert"
    refute note.changed?
    assert_equal 'Note 1', control( note, 'title' ).view.settings[ :text ]
    assert_equal %w[Ann], data( note, 'tags' ).children.map( &:value )
    assert_equal %w[a], data( note, 'rows' ).children.map( &:name )
    assert_equal 1, control( note, 'rows' ).shown_rows.size
    refute note.window.view.settings[ :modified ]
  end

  def test_revert_brings_back_what_was_removed
    note = open_note
    run_cmd "tell #{note.pn}.data.rows to delete_children"
    run_cmd "tell #{note.pn} to revert"
    assert_equal 'first', obj( "#{note.pn}.data.rows.a.text" ).value
    assert_equal 1, control( note, 'rows' ).shown_rows.size
  end

  def test_revert_goes_back_to_the_last_save
    note = changed_note( 'Saved' )
    run_cmd "tell #{note.pn} to save"
    control( note, 'title' ).view.type( 'More' )
    run_cmd "tell #{note.pn} to revert"
    assert_equal 'Saved', data( note, 'title' ).value
  end


  # ---------------------------------------------------------------------
  #    Closing
  # ---------------------------------------------------------------------

  def test_an_unchanged_one_just_closes
    open_note.window.view.close
    assert_nil backend.question
    assert_equal 'closed ', log
  end

  def test_closing_a_changed_one_asks
    note = changed_note
    note.window.view.close
    assert note.window.open?
    assert_equal 'Save changes to Changed?', backend.question[ :title ]
    run_cmd "tell d to answer 'Cancel'"
    assert note.window.open?
    assert note.changed?
  end

  def test_closing_and_saving
    changed_note.window.view.close
    run_cmd "tell d to answer 'Save'"
    assert_equal 'wrote(Changed) closed ', log
    assert_empty obj( 'note' ).open_copies
  end

  def test_closing_without_saving
    note = changed_note
    run_cmd "tell #{note.pn} to close"
    run_cmd %q(tell d to answer "Don't Save")
    assert_equal 'closed ', log
  end

  def test_a_failed_save_does_not_close
    note = changed_note( 'fails' )
    note.window.view.close
    run_cmd "tell d to answer 'Save'"
    assert note.window.open?
  end

  def test_with_no_on_write_nothing_asks
    run_cmd 'tell d to stop'
    load_gloo APP.sub( /  on_write \[script\] :\n.*\n.*\n/, '' ).gsub( /^(d|note|plain|log|names) /, 'x_\1 ' ).gsub( 'into log', 'into x_log' ).gsub( 'put log', 'put x_log' ).gsub( ': names', ': x_names' )
    run_cmd 'tell x_d to start'
    run_cmd "tell x_note to open '1'"
    note = obj( 'x_note' ).open_copies.last
    control( note, 'title' ).view.type( 'Changed' )
    assert note.changed?
    refute note.unsaved?
    run_cmd "tell #{note.pn} to save"
    assert_match( /no on_write script/, @engine.heap.error.value )
    note.window.view.close
    refute note.window.open?
  end

  def test_answering_nothing_is_an_error
    run_cmd "tell d to answer 'Save'"
    assert_equal "Could not answer 'Save': no question with that button is open.", @engine.heap.error.value
  end


  # ---------------------------------------------------------------------
  #    Stopping
  # ---------------------------------------------------------------------

  def test_stopping_asks_about_each_and_closes_none_before_the_last
    changed_note( 'One', '1' )
    changed_note( 'Two', '2' )
    open_note( '3' )
    run_cmd 'tell d to stop'
    assert_equal 'Save changes to One?', backend.question[ :title ]
    run_cmd "tell d to answer 'Save'"
    assert_equal 3, obj( 'note' ).open_copies.size
    assert_equal 'Save changes to Two?', backend.question[ :title ]
    warnings = @engine.log.warning_count
    run_cmd %q(tell d to answer "Don't Save")
    refute backend.running?
    assert_empty obj( 'note' ).open_copies
    assert_equal warnings, @engine.log.warning_count
    assert_equal 'wrote(One) closed closed closed ', log
  end

  def test_cancel_stops_the_stop
    changed_note( 'One', '1' )
    changed_note( 'Two', '2' )
    backend.choose_quit
    run_cmd %q(tell d to answer "Don't Save")
    run_cmd "tell d to answer 'Cancel'"
    assert backend.running?
    assert_equal 2, obj( 'note' ).open_copies.size
    # Asked about both again next time.
    backend.choose_quit
    assert_equal 'Save changes to One?', backend.question[ :title ]
  end

  def test_a_failed_save_stops_the_stop
    changed_note( 'fails' )
    run_cmd 'tell d to stop'
    run_cmd "tell d to answer 'Save'"
    assert backend.running?
  end

  def test_the_loop_ending_anyway_warns
    changed_note
    warnings = @engine.log.warning_count
    @engine.stop_running_app
    assert_nil backend.question
    assert_equal warnings + 1, @engine.log.warning_count
    assert_empty obj( 'note' ).open_copies
  end


  # ---------------------------------------------------------------------
  #    The menus
  # ---------------------------------------------------------------------

  def test_the_menu_items_follow_the_document_in_front
    assert backend.menus[ :save ]
    refute backend.save_enabled
    note = open_note
    refute backend.save_enabled
    control( note, 'title' ).view.type( 'Changed' )
    assert backend.save_enabled
    assert backend.revert_enabled
    run_cmd 'tell plain to open'
    refute backend.save_enabled
    note.window.view.to_front
    assert backend.save_enabled
    backend.choose_save
    assert_equal 'wrote(Changed) ', log
    refute backend.save_enabled
  end

  def test_revert_from_the_menu_asks
    note = changed_note
    backend.choose_revert
    assert_equal 'Revert Changed to the last saved version?', backend.question[ :title ]
    run_cmd "tell d to answer 'Cancel'"
    assert note.changed?
    backend.choose_revert
    run_cmd "tell d to answer 'Revert'"
    refute note.changed?
  end

  def test_no_items_without_a_document_or_switched_off
    run_cmd 'tell d to stop'
    run_cmd 'unload'
    start_app "d [desktop] :\n"
    refute backend.menus[ :save ]
    run_cmd 'tell d to stop'
    run_cmd 'unload'
    start_app "#{APP}bar [menu_bar] :\n  include_save [bool] : false\n".sub( "d [desktop] :\n", "d [desktop] :\n  menu_bar [alias] : bar\n" )
    refute backend.menus[ :save ]
    open_note
    refute backend.menus[ :save ]
  end

end
