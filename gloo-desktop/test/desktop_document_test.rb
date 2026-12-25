# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'desktop_test_helpers'

#
# Documents, and binding by name, on the fake backend.
#
class DesktopDocumentTest < BaseEngineTest

  include DesktopTestHelpers

  # A book, read from no file: on_read makes its data from the path.
  APP = <<~GLOO.freeze
    log [text] :
    names [array] :
      Ann
      Bob
      Cy
    d [desktop] :
    books [can] :
      book [document] :
        params [can] :
          path [string] :
        data [can] :
          title [string] :
          favorite [bool] :
          author [array] :
          read_at [date] :
          medium [string] :
          quotes [can] :
        on_read [script] :
          put log + 'read(' + ^.params.path + ') ' into log
          if ^.params.path = 'bad' then put 1 into no.such.thing
          if ^.params.path = 'warn' then put 'abc' into ^.data.read_at
          unless ^.params.path = '' then put 'About ' + ^.params.path into ^.data.title
          tell ^.data.author to add 'Ann'
          create ^.data.quotes.one as can
          create ^.data.quotes.one.text as string : 'A quote'
        window [window] :
          title [string] : Book
          bind_title [string] : title
          on_closed [script] :
            put log + 'closed(' + ^[document].data.title + ') ' into log
          content [panel] :
            elements [can] :
              form [panel] :
                layout [string] : form
                elements [can] :
                  title [field] :
                    bind [string] : title
                  favorite [checkbox] :
                    bind [string] : favorite
                  author [picker] :
                    bind [string] : author
                    options [alias] : names
                    multiple [bool] : true
                  read_at [date_picker] :
                    bind [string] : read_at
                  medium [choice] :
                    bind [string] : medium
                    options [can] :
                      Book : Book
                      Kindle : Kindle
              heading [label] :
                bind [string] : title
              quotes [table_view] :
                bind [string] : quotes
                headers [can] :
                  text : Quote
              done [button] :
                on_click [script] :
                  tell ^[document] to close
  GLOO

  #
  # The document as declared.
  #
  def book
    return obj( 'books.book' )
  end

  #
  # Open a book, and give its copy.
  #
  def open_book( path )
    run_cmd "tell books.book to open '#{path}'"
    return book.open_copies.last
  end

  #
  # A control in the copy's window, by its path in the content's
  # elements.
  #
  def control( copy, path )
    return obj( "#{copy.pn}.window.content.elements.#{path}" )
  end

  #
  # What the scripts noted.
  #
  def log
    return obj( 'log' ).value
  end


  # ---------------------------------------------------------------------
  #    The type
  # ---------------------------------------------------------------------

  def test_the_type
    assert_equal 'document', DesktopDocument.typename
    assert_equal 'doc', DesktopDocument.short_typename
    assert @dic.find_obj( 'document' )
    assert @dic.find_obj( 'doc' )
    assert_equal 'document', DesktopDocument.doc_data[ :name ]
    refute_empty DesktopDocument.doc_data[ :examples ]
  end

  def test_create_makes_its_children
    run_cmd 'create x as document'
    assert_equal %w[params data on_read window], obj( 'x' ).children.map( &:name )
    assert_kind_of DesktopWindow, obj( 'x.window' )
  end


  # ---------------------------------------------------------------------
  #    Opening
  # ---------------------------------------------------------------------

  def test_open_makes_a_copy_reads_it_and_opens_its_window
    start_app
    copy = open_book( 'emma' )
    assert_equal 'books.book.instances.1', copy.pn
    assert_equal 'emma', copy.find_child( 'params' ).find_child_value( 'path' )
    assert copy.window.open?
    assert_equal 'read(emma) ', log
    refute @engine.error?
  end

  def test_the_definition_is_untouched
    start_app
    open_book( 'emma' )
    assert_equal '', obj( 'books.book.data.title' ).value.to_s
    assert_equal '', obj( 'books.book.params.path' ).value.to_s
    refute book.window.open?
    assert_nil book.window.find_child( 'bound_title' )
  end

  def test_the_same_params_bring_it_to_the_front
    start_app
    emma = open_book( 'emma' )
    open_book( 'dune' )
    run_cmd "tell books.book to open 'emma'"
    assert_equal 2, book.open_copies.size
    assert_equal 'read(emma) read(dune) ', log
    assert_equal 1, emma.window.view.front_count
  end

  def test_blank_params_are_always_a_new_one
    start_app
    run_cmd 'tell books.book to open'
    run_cmd 'tell books.book to open'
    assert_equal 2, book.open_copies.size
  end

  def test_a_copy_told_to_open_comes_to_the_front
    start_app
    copy = open_book( 'emma' )
    run_cmd "tell #{copy.pn} to open"
    assert_equal 1, book.open_copies.size
    run_cmd "tell #{copy.pn} to open 'dune'"
    assert_equal 2, book.open_copies.size
  end

  def test_not_running_is_an_error
    load_gloo
    run_cmd "tell books.book to open 'emma'"
    assert_equal "Could not open books.book: the desktop isn't running (tell app.desktop to start).", @engine.heap.error.value
    assert_equal false, @engine.heap.it.value
    assert_empty book.open_copies
  end

  def test_no_window_is_an_error
    start_app "d [desktop] :\nx [document] :\n  data [can] :\n"
    run_cmd 'tell x to open'
    assert_equal 'Could not open x: it has no window.', @engine.heap.error.value
  end

  def test_too_many_params_is_an_error
    start_app
    run_cmd "tell books.book to open 'emma' 'dune'"
    assert_equal 'Could not open books.book: it takes 1 params, got 2.', @engine.heap.error.value
    assert_empty book.open_copies
  end

  def test_a_param_that_cannot_be_worked_out_opens_nothing
    start_app
    run_cmd 'tell books.book to open no.such.path'
    assert @engine.error?
    assert_empty book.open_copies
  end

  def test_its_window_cannot_be_opened_without_it
    start_app
    run_cmd 'tell books.book.window to open'
    assert_equal 'Could not open books.book.window: open its document instead (tell books.book to open).', @engine.heap.error.value
    refute book.window.open?
  end


  # ---------------------------------------------------------------------
  #    When on_read fails
  # ---------------------------------------------------------------------

  def test_an_error_in_on_read_shows_a_message_and_opens_nothing
    start_app
    run_cmd "tell books.book to open 'bad'"
    assert_empty book.open_copies
    assert_empty obj( 'd' ).open_windows
    assert_equal false, @engine.heap.it.value
    title, text = obj( 'd' ).backend.messages.first
    assert_equal 'Could not open book', title
    assert_match( /no\.such\.thing/, text )
    assert_equal 1, obj( 'd' ).backend.messages.size
  end

  def test_it_can_be_opened_again_after_failing
    start_app
    run_cmd "tell books.book to open 'bad'"
    run_cmd "tell books.book to open 'bad'"
    assert_equal 2, obj( 'd' ).backend.messages.size
    assert open_book( 'emma' ).window.open?
  end

  def test_a_warning_in_on_read_does_not_stop_it
    start_app
    assert open_book( 'warn' ).window.open?
    assert_empty obj( 'd' ).backend.messages
  end


  # ---------------------------------------------------------------------
  #    Closing
  # ---------------------------------------------------------------------

  def test_closing_the_window_removes_the_copy
    start_app
    copy = open_book( 'emma' )
    copy.window.view.close
    assert_empty book.open_copies
    assert_nil obj( 'books.book.instances' )
    assert_equal 'read(emma) closed(About emma) ', log
    assert_equal 'read(emma) closed(About emma) read(emma) ', open_book( 'emma' ) && log
  end

  def test_close_from_its_own_button
    start_app
    copy = open_book( 'emma' )
    control( copy, 'done' ).view.click
    assert_empty book.open_copies
    refute @engine.error?
  end

  def test_the_definition_cannot_be_closed
    start_app
    run_cmd 'tell books.book to close'
    assert_equal "Could not close books.book: it isn't an open document.", @engine.heap.error.value
  end

  def test_stopping_the_desktop_closes_them_all
    start_app
    open_book( 'emma' )
    open_book( 'dune' )
    run_cmd 'tell d to stop'
    assert_empty book.open_copies
  end


  # ---------------------------------------------------------------------
  #    Binding by name
  # ---------------------------------------------------------------------

  def test_controls_show_their_documents_data
    start_app
    emma = open_book( 'emma' )
    dune = open_book( 'dune' )
    assert_equal 'About emma', control( emma, 'form.elements.title' ).view.settings[ :text ]
    assert_equal 'About dune', control( dune, 'form.elements.title' ).view.settings[ :text ]
    assert_equal 'About emma', control( emma, 'heading' ).view.settings[ :text ]
    assert_equal 1, control( emma, 'quotes' ).shown_rows.size
  end

  def test_typing_changes_only_its_own_document
    start_app
    emma = open_book( 'emma' )
    dune = open_book( 'dune' )
    control( emma, 'form.elements.title' ).view.type( 'Emma' )
    assert_equal 'Emma', emma.find_child( 'data' ).find_child_value( 'title' )
    assert_equal 'About dune', dune.find_child( 'data' ).find_child_value( 'title' )
    assert_equal 'Emma', control( emma, 'heading' ).view.settings[ :text ]
  end

  def test_every_kind_of_input_writes_to_the_data
    start_app
    copy = open_book( 'emma' )
    data = copy.find_child( 'data' )
    control( copy, 'form.elements.favorite' ).view.click
    assert_equal true, data.find_child_value( 'favorite' )
    control( copy, 'form.elements.medium' ).view.pick( 1 )
    assert_equal 'Kindle', data.find_child_value( 'medium' )
    control( copy, 'form.elements.read_at' ).view.pick( Date.new( 2026, 12, 25 ) )
    assert_match( /2026/, data.find_child_value( 'read_at' ).to_s )
    run_cmd "tell #{control( copy, 'form.elements.author' ).pn} to pick 'Ann' 'Bob'"
    assert_equal %w[Ann Bob], data.find_child( 'author' ).children.map( &:value )
    refute @engine.error?
  end

  def test_a_change_from_a_script_shows
    start_app
    copy = open_book( 'emma' )
    run_cmd "put 'New' into #{copy.pn}.data.title"
    assert_equal 'New', control( copy, 'form.elements.title' ).view.settings[ :text ]
  end

  def test_bind_replaces_the_controls_own_value
    start_app APP.sub( "title [field] :\n", "title [field] :\n                value [string] : old\n" )
    copy = open_book( 'emma' )
    assert_equal 'About emma', control( copy, 'form.elements.title' ).view.settings[ :text ]
  end

  def test_a_name_that_is_not_in_the_data_warns
    start_app APP.sub( 'bind [string] : favorite', 'bind [string] : nope' )
    warnings = @engine.log.warning_count
    copy = open_book( 'emma' )
    assert copy.window.open?
    assert_operator @engine.log.warning_count, :>, warnings
  end

  def test_bind_outside_a_document_warns
    start_app "d [desktop] :\nw [window] :\n  content [panel] :\n    elements [can] :\n      f [field] :\n        bind [string] : title\n"
    warnings = @engine.log.warning_count
    run_cmd 'tell w to open'
    assert obj( 'w' ).open?
    assert_equal warnings + 1, @engine.log.warning_count
  end


  # ---------------------------------------------------------------------
  #    The window's title and place
  # ---------------------------------------------------------------------

  def test_the_title_follows_bind_title
    start_app
    copy = open_book( 'emma' )
    assert_equal 'About emma', copy.window.title_value
    run_cmd "put 'New' into #{copy.pn}.data.title"
    assert_equal 'New', copy.window.view.settings[ :title ]
    run_cmd "put '' into #{copy.pn}.data.title"
    assert_equal 'Book', copy.window.view.settings[ :title ]
  end

  def test_new_windows_cascade
    start_app
    first = open_book( 'emma' ).window.view.place
    second = open_book( 'dune' ).window.view.place
    assert_equal first[ :x ] + 24, second[ :x ]
    assert_equal first[ :y ] + 24, second[ :y ]
  end

  def test_a_new_window_has_the_size_the_last_one_closed_had
    Dir.mktmpdir do |dir|
      @engine.settings.define_singleton_method( :config_path ) { dir }
      start_app APP.sub( "d [desktop] :\n", "d [desktop] :\n  code [string] : docs\n" )
      copy = open_book( 'emma' )
      centred = copy.window.view.place
      copy.window.view.move_to( 300, 200, 500, 450 )
      copy.window.close_window
      place = open_book( 'dune' ).window.view.place
      assert_equal [ 500, 450 ], place.values_at( :width, :height )
      refute_equal [ 300, 200 ], place.values_at( :x, :y )
      refute_equal centred, place
      saved = File.read( File.join( dir, 'docs.windows.gloo' ) )
      refute_match( /instances/, saved )
    end
  end

  def test_the_cascade_starts_again_at_the_edge_of_the_screen
    start_app
    first = open_book( 'emma' ).window.view.place
    40.times { |i| open_book( "book #{i}" ) }
    places = book.open_copies.map { |c| c.window.view.place }
    assert( places.all? { |p| p[ :x ] + p[ :width ] <= 1440 && p[ :y ] + p[ :height ] <= 900 } )
    assert_equal first[ :width ], places.last[ :width ]
  end

end
