# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# The table view's rows, shown_count and reload, and the prepare step
# that makes shown_count before any view is built, on the fake backend.
#
class DesktopTableViewTest < BaseEngineTest

  include DesktopTestHelpers

  # A label bound to the table's count before it, and one after.
  APP = <<~GLOO.freeze
    d [desktop] :
    books [can] :
      all [array] :
        [can] :
          title [string] : Emma
          author [string] : Jane Austen
        [can] :
          title [string] : Dune
          author [string] : Frank Herbert
      numbered [can] :
        1 [can] :
          title [string] : Persuasion
          author [string] : Jane Austen
    w [window] :
      content [panel] :
        elements [can] :
          before [label] :
            text [alias] : w.content.elements.table.shown_count
          table [table_view] :
            data [alias] : books.all
            headers [can] :
              title : Title
              author : Author
          after [label] :
            text [alias] : w.content.elements.table.shown_count
  GLOO

  TABLE = 'w.content.elements.table'.freeze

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
  # The table's shown_count.
  #
  def shown_count
    return obj( "#{TABLE}.shown_count" ).value
  end


  # ---------------------------------------------------------------------
  #    The type
  # ---------------------------------------------------------------------

  def test_the_type
    assert_equal 'table_view', DesktopTableView.typename
    assert_equal 'tblv', DesktopTableView.short_typename
    %w[table_view tblv].each { |name| assert @dic.find_obj( name ), name }
    assert_equal 'table_view', DesktopTableView.doc_data[ :name ]
  end

  def test_create_adds_its_children
    start_app "d [desktop] :\n"
    run_cmd 'create t as table_view'
    %w[data headers shown_count].each { |name| assert obj( 't' ).find_child( name ), name }
  end


  # ---------------------------------------------------------------------
  #    Rows
  # ---------------------------------------------------------------------

  def test_the_rows_and_columns
    open_app
    view = control( 'table' )
    assert_equal :table, view.kind
    assert_equal %w[Title Author], view.settings[ :columns ]
    assert_equal [ [ 'Emma', 'Jane Austen' ], [ 'Dune', 'Frank Herbert' ] ], view.settings[ :rows ]
  end

  def test_a_numbered_container_works_too
    open_app APP.sub( 'data [alias] : books.all', 'data [alias] : books.numbered' )
    assert_equal [ [ 'Persuasion', 'Jane Austen' ] ], control( 'table' ).settings[ :rows ]
  end

  def test_without_headers_the_first_rows_children_are_shown
    source = APP.sub( "        headers [can] :\n          title : Title\n          author : Author\n", '' )
    open_app source
    assert_equal %w[title author], control( 'table' ).settings[ :columns ]
  end

  def test_blank_data_shows_no_rows
    open_app APP.sub( 'data [alias] : books.all', 'data [alias] :' )
    assert_empty control( 'table' ).settings[ :rows ]
    assert_equal 0, shown_count
  end


  # ---------------------------------------------------------------------
  #    The prepare step and shown_count
  # ---------------------------------------------------------------------

  def test_shown_count_is_made_and_set_as_the_window_opens
    load_gloo
    refute obj( "#{TABLE}.shown_count" ), 'not there until the window opens'
    run_cmd 'tell d to start'
    run_cmd 'tell w to open'
    assert_equal 2, shown_count
  end

  def test_a_label_bound_to_shown_count_finds_it_before_or_after_the_table
    warnings = capture_warnings { open_app }
    assert_empty warnings
    assert_equal '2', control( 'before' ).settings[ :text ]
    assert_equal '2', control( 'after' ).settings[ :text ]
  end

  def test_a_shown_count_already_there_is_set
    open_app APP.sub( "            data [alias] : books.all\n", "            data [alias] : books.all\n            shown_count [int] : 99\n" )
    assert_equal 2, shown_count
  end


  # ---------------------------------------------------------------------
  #    Following the data
  # ---------------------------------------------------------------------

  def test_adding_to_the_array_reloads_the_rows
    open_app
    run_cmd "tell books.all to add_new ('can')"
    assert_equal 3, control( 'table' ).settings[ :rows ].size
    assert_equal 3, shown_count
    assert_equal '3', control( 'after' ).settings[ :text ]
  end

  def test_removing_from_the_array_reloads_the_rows
    open_app
    run_cmd 'tell books.all to remove_at (0)'
    assert_equal [ [ 'Dune', 'Frank Herbert' ] ], control( 'table' ).settings[ :rows ]
    assert_equal '1', control( 'before' ).settings[ :text ]
  end

  def test_pointing_data_somewhere_new_reloads_the_rows
    open_app
    run_cmd "put 'books.numbered' into #{TABLE}.data*"
    assert_equal [ [ 'Persuasion', 'Jane Austen' ] ], control( 'table' ).settings[ :rows ]
    assert_equal 1, shown_count
  end

  def test_a_change_inside_a_row_needs_reload
    open_app
    run_cmd "put 'Emma (2)' into books.all.0.title"
    assert_equal 'Emma', control( 'table' ).settings[ :rows ].first.first
    run_cmd "tell #{TABLE} to reload"
    assert_equal 'Emma (2)', control( 'table' ).settings[ :rows ].first.first
  end

  def test_reload_with_the_window_closed_sets_shown_count
    open_app
    run_cmd 'tell w to close'
    run_cmd "tell books.all to add_new ('can')"
    run_cmd "tell #{TABLE} to reload"
    assert_equal 3, shown_count
  end


  # ---------------------------------------------------------------------
  #    Sorting
  # ---------------------------------------------------------------------

  # Books with a blank author and a number column, and scripts that
  # count selections and openings.
  SORTING = <<~GLOO.freeze
    d [desktop] :
    selects [int] : 0
    opens [int] : 0
    books [can] :
      all [array] :
        [can] :
          title [string] : Emma
          author [string] : Jane Austen
          pages [int] : 474
        [can] :
          title [string] : dune
          author [string] :
          pages [int] : 896
        [can] :
          title [string] : Anathem
          author [string] : Neal Stephenson
          pages [int] : 96
    w [window] :
      content [panel] :
        elements [can] :
          table [table_view] :
            data [alias] : books.all
            selected [alias] :
            headers [can] :
              title : Title
              author : Author
              pages : Pages
            widths [can] :
              title [int] : 300
              pages [int] : 60
            on_select [script] :
              put selects + 1 into selects
            on_open [script] :
              put opens + 1 into opens
  GLOO

  #
  # The titles, in the order shown.
  #
  def titles
    return control( 'table' ).settings[ :rows ].map( &:first )
  end

  def test_unsorted_rows_are_in_datas_order
    open_app SORTING
    assert_equal %w[Emma dune Anathem], titles
    assert_nil control( 'table' ).settings[ :sort ]
  end

  def test_clicking_a_heading_sorts_ignoring_case_and_again_reverses
    open_app SORTING
    control( 'table' ).click_heading( 0 )
    assert_equal %w[Anathem dune Emma], titles
    assert_equal( { column: 0, ascending: true }, control( 'table' ).settings[ :sort ] )
    control( 'table' ).click_heading( 0 )
    assert_equal %w[Emma dune Anathem], titles
    assert_equal( { column: 0, ascending: false }, control( 'table' ).settings[ :sort ] )
  end

  def test_blanks_sort_last_both_ways
    open_app SORTING
    control( 'table' ).click_heading( 1 )
    assert_equal %w[Emma Anathem dune], titles
    control( 'table' ).click_heading( 1 )
    assert_equal %w[Anathem Emma dune], titles
  end

  def test_numbers_sort_as_numbers
    open_app SORTING
    control( 'table' ).click_heading( 2 )
    assert_equal %w[Anathem Emma dune], titles
  end

  def test_sort_never_changes_the_data
    open_app SORTING
    control( 'table' ).click_heading( 0 )
    assert_equal 'Emma', obj( 'books.all.0.title' ).value
  end

  def test_the_sort_message
    open_app SORTING
    run_cmd "tell #{TABLE} to sort ('title')"
    assert_equal %w[Anathem dune Emma], titles
  end

  def test_sorting_by_something_not_a_column_is_an_error
    open_app SORTING
    errors = capture_errors { run_cmd "tell #{TABLE} to sort ('isbn')" }
    assert_equal 1, errors.size
    assert_match( /Could not sort w\.content\.elements\.table: 'isbn' is not one of its columns\./, errors.first )
  end

  def test_widths
    open_app SORTING
    assert_equal [ 300, nil, 60 ], control( 'table' ).settings[ :widths ]
  end


  # ---------------------------------------------------------------------
  #    Selecting
  # ---------------------------------------------------------------------

  def test_selecting_a_row_points_selected_at_it_and_runs_on_select
    open_app SORTING
    control( 'table' ).select_row( 1 )
    assert_equal 'books.all.1', obj( TABLE ).find_child( 'selected' ).value
    assert_equal 'dune', obj( "#{TABLE}.selected.title" ).value
    assert_equal 1, obj( 'selects' ).value
  end

  def test_selecting_the_same_row_again_does_not_run_on_select
    open_app SORTING
    control( 'table' ).select_row( 1 )
    control( 'table' ).select_row( 1 )
    assert_equal 1, obj( 'selects' ).value
  end

  def test_a_sort_keeps_the_same_row_selected
    open_app SORTING
    control( 'table' ).select_row( 0 )
    control( 'table' ).click_heading( 0 )
    assert_equal 2, control( 'table' ).settings[ :selected ]
    assert_equal 'Emma', obj( "#{TABLE}.selected.title" ).value
    assert_equal 1, obj( 'selects' ).value
  end

  def test_an_add_before_it_keeps_the_same_row_at_its_new_path
    open_app SORTING
    control( 'table' ).select_row( 2 )
    run_cmd "tell books.all to insert_at (0 'x')"
    assert_equal 'books.all.3', obj( TABLE ).find_child( 'selected' ).value
    assert_equal 'Anathem', obj( "#{TABLE}.selected.title" ).value
    assert_equal 3, control( 'table' ).settings[ :selected ]
    assert_equal 1, obj( 'selects' ).value
  end

  def test_a_remove_before_it_keeps_the_same_row
    open_app SORTING
    control( 'table' ).select_row( 2 )
    run_cmd 'tell books.all to remove_at (0)'
    assert_equal 'Anathem', obj( "#{TABLE}.selected.title" ).value
    assert_equal 1, obj( 'selects' ).value
  end

  def test_removing_the_selected_row_clears_it_and_runs_on_select
    open_app SORTING
    control( 'table' ).select_row( 1 )
    run_cmd 'tell books.all to remove_at (1)'
    assert_equal '', obj( TABLE ).find_child( 'selected' ).value
    assert_nil control( 'table' ).settings[ :selected ]
    assert_equal 2, obj( 'selects' ).value
  end

  def test_a_reload_keeps_the_selection_without_on_select
    open_app SORTING
    control( 'table' ).select_row( 1 )
    run_cmd "tell #{TABLE} to reload"
    assert_equal 'dune', obj( "#{TABLE}.selected.title" ).value
    assert_equal 1, obj( 'selects' ).value
  end

  def test_a_script_pointing_selected_at_a_row_selects_it
    open_app SORTING
    run_cmd "put 'books.all.2' into #{TABLE}.selected*"
    assert_equal 2, control( 'table' ).settings[ :selected ]
    assert_equal 1, obj( 'selects' ).value
  end

  def test_a_script_pointing_selected_at_something_else_clears_it
    open_app SORTING
    control( 'table' ).select_row( 1 )
    run_cmd "put 'books' into #{TABLE}.selected*"
    assert_nil control( 'table' ).settings[ :selected ]
    assert_equal '', obj( TABLE ).find_child( 'selected' ).value
    assert_equal 2, obj( 'selects' ).value
  end

  def test_selected_when_the_window_opens_is_shown
    open_app SORTING.sub( 'selected [alias] :', 'selected [alias] : books.all.1' )
    assert_equal 1, control( 'table' ).settings[ :selected ]
    assert_equal 0, obj( 'selects' ).value
  end


  # ---------------------------------------------------------------------
  #    Opening
  # ---------------------------------------------------------------------

  def test_opening_a_row_selects_it_and_runs_on_open
    open_app SORTING
    control( 'table' ).open_row( 2 )
    assert_equal 'Anathem', obj( "#{TABLE}.selected.title" ).value
    assert_equal 1, obj( 'opens' ).value
  end

  def test_the_open_message_opens_the_selected_row
    open_app SORTING
    control( 'table' ).select_row( 0 )
    run_cmd "tell #{TABLE} to open"
    assert_equal 1, obj( 'opens' ).value
  end

  def test_open_with_nothing_selected_does_nothing
    open_app SORTING
    run_cmd "tell #{TABLE} to open"
    assert_equal 0, obj( 'opens' ).value
  end


  # ---------------------------------------------------------------------
  #    cells
  # ---------------------------------------------------------------------

  def test_a_cells_child_warns
    source = SORTING.sub( /^( *)on_open \[script\] :\n/ ) { "#{$1}cells [can] :\n#{$1}on_open [script] :\n" }
    refute_equal SORTING, source
    warnings = capture_warnings { open_app source }
    assert_equal 1, warnings.size
    assert_match( /cells is not used on the desktop/, warnings.first )
  end


  # ---------------------------------------------------------------------
  #    The search box
  # ---------------------------------------------------------------------

  #
  # Open SORTING with a search box, its criteria given.
  #
  def open_with_filter( criteria = '' )
    source = SORTING.sub( /^( *)selected \[alias\] :\n/ ) do
      "#{$1}filter [can] :\n#{$1}  criteria [string] : #{criteria}\n" \
        "#{$1}  placeholder [string] : Search…\n#{$1}selected [alias] :\n"
    end
    refute_equal SORTING, source
    open_app source
  end

  def test_no_filter_no_search_box
    open_app SORTING
    assert_nil control( 'table' ).settings[ :filter ]
  end

  def test_the_search_box
    open_with_filter
    assert_equal( { criteria: '', placeholder: 'Search…' }, control( 'table' ).settings[ :filter ] )
    assert_equal 3, shown_count
  end

  def test_typing_narrows_the_rows_in_any_shown_column_ignoring_case
    open_with_filter
    control( 'table' ).type_in_filter( 'AUSTEN' )
    assert_equal %w[Emma], titles
    assert_equal 'AUSTEN', obj( "#{TABLE}.filter.criteria" ).value
    assert_equal 1, shown_count
    control( 'table' ).type_in_filter( 'e' )
    assert_equal %w[Emma dune Anathem], titles
  end

  def test_a_number_column_is_searched_too
    open_with_filter
    control( 'table' ).type_in_filter( '96' )
    assert_equal %w[dune Anathem], titles
  end

  def test_clearing_the_search_shows_every_row
    open_with_filter
    control( 'table' ).type_in_filter( 'dune' )
    control( 'table' ).type_in_filter( '' )
    assert_equal 3, shown_count
  end

  def test_criteria_at_open_is_applied
    open_with_filter 'neal'
    assert_equal %w[Anathem], titles
    assert_equal 1, shown_count
  end

  def test_a_script_setting_criteria_narrows_the_rows
    open_with_filter
    run_cmd "put 'emma' into #{TABLE}.filter.criteria"
    assert_equal %w[Emma], titles
    assert_equal 'emma', control( 'table' ).settings[ :filter ][ :criteria ]
  end

  def test_a_search_keeps_the_selected_row_if_it_still_shows
    open_with_filter
    control( 'table' ).select_row( 2 )
    control( 'table' ).type_in_filter( 'an' )
    assert_equal 'Anathem', obj( "#{TABLE}.selected.title" ).value
    assert_equal 1, obj( 'selects' ).value
  end

  def test_a_search_that_hides_the_selected_row_clears_it
    open_with_filter
    control( 'table' ).select_row( 0 )
    control( 'table' ).type_in_filter( 'dune' )
    assert_equal '', obj( TABLE ).find_child( 'selected' ).value
    assert_equal 2, obj( 'selects' ).value
  end

  def test_a_search_is_sorted_too
    open_with_filter
    control( 'table' ).click_heading( 0 )
    control( 'table' ).type_in_filter( 'e' )
    assert_equal %w[Anathem dune Emma], titles
  end

  def test_enter_in_the_box_selects_the_first_row_if_none_is
    open_with_filter
    control( 'table' ).type_in_filter( '96' )
    control( 'table' ).enter_in_filter
    assert_equal 'dune', obj( "#{TABLE}.selected.title" ).value
    control( 'table' ).select_row( 1 )
    control( 'table' ).enter_in_filter
    assert_equal 'Anathem', obj( "#{TABLE}.selected.title" ).value
  end

  def test_enter_with_no_rows_shown_selects_nothing
    open_with_filter
    control( 'table' ).type_in_filter( 'zzz' )
    control( 'table' ).enter_in_filter
    assert_equal 0, obj( 'selects' ).value
  end

  def test_changing_the_placeholder_shows
    open_with_filter
    run_cmd "put 'Find a book' into #{TABLE}.filter.placeholder"
    assert_equal 'Find a book', control( 'table' ).settings[ :filter ][ :placeholder ]
  end

end
