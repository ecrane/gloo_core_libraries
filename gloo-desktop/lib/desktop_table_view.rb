# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A table: [table_view]. Rows of data in columns, with gloo-db's
# [table] shape (Design Q8):
#   data         the rows: an alias to an array or a container, its
#                children in order, each row a container
#   headers      the columns shown, in order: each child's name is a
#                row child, its value the heading. Without it, the first
#                row's children.
#   filter       a search box above the table (optional): criteria,
#                the text searched for; placeholder, shown while
#                it's empty. A row shows if any shown column contains
#                criteria, ignoring case.
#   widths       a column's width in pixels, by its name (optional); the
#                last column fills the rest
#   selected     an alias the table points at the selected row (blank
#                for none). A script pointing it at a row selects it.
#   on_select    run when the selected row changes
#   on_open      run when a row is opened: double-click, or Enter
#   shown_count  how many rows are shown, kept by the table (read it,
#                don't set it)
#
# In the search box, Down moves into the rows, and Enter does too,
# selecting the first row if none is. Enter on a row opens it.
#
# Sorting is by clicking a heading (again to reverse), or `sort`. It's
# the table's own order, never the data's; blanks go last both ways.
#
# The table follows data: pointing it somewhere new, or an array's adds
# and removes (through binding), reloads the rows. A change inside a row
# isn't followed: tell the table to reload.
#
# The selection stays on the same row (the object, not its position)
# across a reload, a sort or a search, and `selected` is pointed at its new path.
# It's never moved by the table itself: when its row goes, or the
# search hides it, it's cleared.
#
# shown_count is made, if it's missing, as the window starts to open,
# before any view is built: so a label bound to it from anywhere in the
# window finds it. A cells child (gloo-web's cell templates) isn't used
# on the desktop, and warns.
#

class DesktopTableView < Gloo::Core::Obj

  include DesktopScript
  include DesktopControl
  include DesktopErrors

  KEYWORD = 'table_view'.freeze
  KEYWORD_SHORT = 'tblv'.freeze
  DATA = 'data'.freeze
  HEADERS = 'headers'.freeze
  FILTER = 'filter'.freeze
  CRITERIA = 'criteria'.freeze
  PLACEHOLDER = 'placeholder'.freeze
  FILTER_CRITERIA = "#{FILTER}.#{CRITERIA}".freeze
  FILTER_PLACEHOLDER = "#{FILTER}.#{PLACEHOLDER}".freeze
  WIDTHS = 'widths'.freeze
  SELECTED = 'selected'.freeze
  ON_SELECT = 'on_select'.freeze
  ON_OPEN = 'on_open'.freeze
  SHOWN_COUNT = 'shown_count'.freeze
  CELLS = 'cells'.freeze

  # The settings followed while the window is open.
  FOLLOWED = [ DATA, SELECTED ].freeze
  BOUND = DATA

  NOT_A_COLUMN_ERR = "Could not sort %s: '%s' is not one of its columns.".freeze
  CELLS_WARN = '%s: cells is not used on the desktop; shape the data when the rows are made.'.freeze

  #
  # The name of the object type.
  #
  def self.typename
    return KEYWORD
  end

  #
  # The short name of the object type.
  #
  def self.short_typename
    return KEYWORD_SHORT
  end

  #
  # A table is more than a line tall.
  #
  def tall?
    return true
  end


  # ---------------------------------------------------------------------
  #    Children
  # ---------------------------------------------------------------------

  #
  # Does this object have children to add when it's created
  # (with create, not when a file is loaded)?
  #
  def add_children_on_create?
    return true
  end

  #
  # Add the default children.
  #
  def add_default_children
    fac = @engine.factory
    fac.create_alias DATA, '', self
    fac.create_can HEADERS, self
    fac.create_alias SELECTED, '', self
    fac.create_int SHOWN_COUNT, 0, self
    fac.create_script ON_OPEN, '', self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + CONTROL_MESSAGES + %w[reload sort open]
  end

  #
  # Read the rows again from data: after a change inside a row, which
  # the table doesn't follow. shown_count follows.
  #
  def msg_reload
    refresh
  end

  #
  # Sort by a column (its name), as clicking its heading does: again to
  # reverse. An error for a name that isn't one of the columns.
  #
  def msg_sort
    return unless params_given?( 1 )

    name, ok = param_value( 0 )
    return unless ok

    name = name.to_s
    unless columns.any? { |n, _h| n == name }
      return failed( format( NOT_A_COLUMN_ERR, pn, name ) )
    end

    sort_by_column( name )
  end

  #
  # Open the selected row, as a double-click does: on_open runs.
  # Nothing with no row selected.
  #
  def msg_open
    run_desktop_script ON_OPEN if selected_row
  end


  # ---------------------------------------------------------------------
  #    The rows
  # ---------------------------------------------------------------------

  #
  # The rows: data's children, in order (an array's or a container's).
  # None if data is blank or isn't found.
  #
  def rows
    data = find_child( DATA ) ? find_child_resolve_alias( DATA ) : nil
    return data ? data.children : []
  end

  #
  # The rows shown, in the order shown: those the search finds, sorted.
  #
  def shown_rows
    @shown ||= sorted( rows.select { |row| matches?( row ) } )
  end

  #
  # The search text, or blank: filter's criteria.
  #
  def criteria
    return filter_value( CRITERIA )
  end

  #
  # The columns shown, in order: [ name, heading ] for each child of
  # headers, or for each child of the first row without headers.
  #
  def columns
    headers = find_child( HEADERS )
    if headers && !headers.children.empty?
      return headers.children.map { |h| [ h.name, h.value.to_s ] }
    end

    first = rows.first
    return first ? first.children.map { |c| [ c.name, c.name ] } : []
  end

  #
  # The selected row: the row object, while the window is open; otherwise
  # what selected points to. Nil for none.
  #
  def selected_row
    return @selected_row if @view

    return find_child( SELECTED ) ? find_child_resolve_alias( SELECTED ) : nil
  end

  #
  # As the window starts to open, before any view is built: make
  # shown_count if it's missing, and set it; take the selection from
  # selected; warn about a cells child.
  #
  def prepare
    @engine.warn format( CELLS_WARN, pn ) if find_child( CELLS )
    @engine.factory.create_int SHOWN_COUNT, 0, self unless find_child( SHOWN_COUNT )
    @shown = nil
    @selected_row = find_child( SELECTED ) ? find_child_resolve_alias( SELECTED ) : nil
    @selected_row = nil unless shown?( @selected_row )
    point_selected_at( @selected_row )
    set_shown_count
  end

  #
  # The window has closed: forget the view and the rows shown.
  #
  def forget_view
    super
    @shown = nil
  end

  #
  # A setting changed while the window is open. A change to data (it,
  # or what it points to) reloads the rows. selected pointed at a row
  # selects it.
  #
  def setting_changed( name )
    return refresh if ( name == DATA || name == FILTER_CRITERIA ) && @view
    return @view.update( view_settings ) if name == FILTER_PLACEHOLDER && @view
    return selected_changed if name == SELECTED && @view

    super
  end


  # ---------------------------------------------------------------------
  #    Called by the view
  # ---------------------------------------------------------------------

  #
  # A person selected the row at a position on screen.
  #
  def view_selected( index )
    select_row( shown_rows[ index ] )
  end

  #
  # A person opened the row at a position on screen (double-click,
  # Enter): it's selected, and on_open runs.
  #
  def view_opened( index )
    select_row( shown_rows[ index ] )
    run_desktop_script ON_OPEN if @selected_row
  end

  #
  # A person typed in the search box: criteria is set to the text, and
  # the rows follow.
  #
  def view_filtered( text )
    child = find_child( FILTER )&.find_child( CRITERIA )
    return unless child

    child.set_value( text.to_s ) unless child.value.to_s == text.to_s
  end

  #
  # A person pressed Enter in the search box: focus moves to the rows,
  # and the first is selected if none is.
  #
  def view_filter_entered
    select_row( shown_rows.first ) if @selected_row.nil? && !shown_rows.empty?
  end

  #
  # A person clicked a column's heading (by position): sort by it.
  #
  def view_sorted( column )
    name = columns[ column ]&.first
    sort_by_column( name ) if name
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # The table's settings, as the backend wants them: the columns, each
  # row's cells as text, in the order shown, which is selected, and the
  # sort.
  #
  def view_settings
    cols = columns
    return {
      columns: cols.map { |_name, heading| heading },
      widths: cols.map { |name, _h| width_of( name ) },
      rows: shown_rows.map { |row| cols.map { |name, _h| cell_text( row, name ) } },
      filter: filter_setting,
      selected: shown_index( @selected_row ),
      sort: sort_setting( cols ),
      visible: visible?,
      stretch: stretch?
    }
  end

  #
  # Add the table to the window's view.
  #
  def make_view( window_view, parent )
    return window_view.add_table( parent, view_settings, self )
  end


  private

  #
  # Work out the rows shown again (the data, sorted), keeping the same
  # row selected; set shown_count; show them.
  #
  def refresh
    @shown = nil
    keep_selection
    set_shown_count
    @view&.update( view_settings )
  end

  #
  # Sort by the column (its name); again to reverse.
  #
  def sort_by_column( name )
    @ascending = @sort_name == name ? !@ascending : true
    @sort_name = name
    refresh
  end

  #
  # The rows sorted by the sort column: blanks last both ways, numbers
  # as numbers, text ignoring case. Unsorted, in data's order.
  #
  def sorted( list )
    return list unless @sort_name

    filled, blank = list.partition { |row| !cell_text( row, @sort_name ).strip.empty? }
    filled = filled.each_with_index.sort_by { |row, i| [ sort_key( row ), i ] }.map( &:first )
    filled.reverse! unless @ascending
    return filled + blank
  end

  #
  # Does the row show, with the search? Yes if there's no search text,
  # or any shown column contains it, ignoring case.
  #
  def matches?( row )
    text = criteria.strip.downcase
    return true if text.empty?

    return columns.any? { |name, _h| cell_text( row, name ).downcase.include?( text ) }
  end

  #
  # The search box, as the view wants it: its text and placeholder, or
  # nil with no filter.
  #
  def filter_setting
    return nil unless find_child( FILTER )

    return { criteria: criteria, placeholder: filter_value( PLACEHOLDER ) }
  end

  #
  # A child of filter, as text; blank if it's missing.
  #
  def filter_value( name )
    return find_child( FILTER )&.find_child( name )&.value.to_s
  end

  #
  # A row's sort key: [ 0, number ] for a number, [ 1, text ] for text.
  #
  def sort_key( row )
    value = row.find_child_value( @sort_name )
    return value.is_a?( Numeric ) ? [ 0, value ] : [ 1, value.to_s.downcase ]
  end

  #
  # The sort, as the view wants it (the arrow): the column's position and
  # the direction, or nil.
  #
  def sort_setting( cols )
    index = cols.index { |name, _h| name == @sort_name }
    return index ? { column: index, ascending: @ascending } : nil
  end

  #
  # A cell's text: the row's child of that name.
  #
  def cell_text( row, name )
    return row.find_child_value( name ).to_s
  end

  #
  # A column's width in pixels from widths, or nil.
  #
  def width_of( name )
    widths = find_child( WIDTHS )
    width = widths&.find_child_value( name ).to_i
    return width.positive? ? width : nil
  end

  #
  # Is the row one of those shown?
  #
  def shown?( row )
    return !shown_index( row ).nil?
  end

  #
  # The row's position on screen, or nil.
  #
  def shown_index( row )
    return nil unless row

    return shown_rows.index { |r| r.equal?( row ) }
  end

  #
  # Select a row (nil for none). If it's a different row, selected
  # points at it and on_select runs.
  #
  def select_row( row )
    return if row.equal?( @selected_row )

    @selected_row = row
    point_selected_at( row )
    @view&.update( view_settings )
    run_desktop_script ON_SELECT
  end

  #
  # After the rows changed: the same row stays selected, with selected
  # pointed at its path now (an array renames its items); if it's gone,
  # the selection is cleared and on_select runs.
  #
  def keep_selection
    return unless @selected_row
    return point_selected_at( @selected_row ) if shown?( @selected_row )

    select_row( nil )
  end

  #
  # selected was pointed somewhere by a script: select that row, or
  # clear the selection if it isn't one of the rows shown.
  #
  def selected_changed
    return if @pointing

    row = find_child_resolve_alias( SELECTED )
    select_row( shown?( row ) ? row : nil )
    point_selected_at( @selected_row ) unless shown?( row )
  end

  #
  # Point selected at the row (blank for none), adding it if it's
  # missing. Only if it changed; the table hears its own change but
  # ignores it.
  #
  def point_selected_at( row )
    path = row ? row.pn : ''
    child = find_child( SELECTED )
    return if child&.value.to_s == path
    return if child.nil? && path.empty?

    @pointing = true
    child ? child.set_value( path ) : @engine.factory.create_alias( SELECTED, path, self )
  ensure
    @pointing = false
  end

  #
  # Set shown_count to the number of rows shown, if it changed.
  #
  def set_shown_count
    child = find_child( SHOWN_COUNT )
    return unless child

    count = shown_rows.size
    child.set_value( count ) unless child.value == count
  end


  # ---------------------------------------------------------------------
  #    Object Documentation
  # ---------------------------------------------------------------------

  public

  #
  # Get the object's documentation data.
  #
  def self.doc_data
    {
      :name => KEYWORD,
      :shortcut => KEYWORD_SHORT,
      :description => 'A table: rows of data in columns, with gloo-db\'s table shape (headers, data). ' \
                      'Click a heading to sort (again to reverse); double-click a row, or press Enter on it, to open it.',
      :children => [
        '{data} (alias) — the rows: an array or a container, its children in order, each row a container.',
        '{headers} (container) — the columns shown, in order: each child\'s name is a row child, its value the heading. Without it, the first row\'s children.',
        '{filter} (container) — a search box above the table (optional): {criteria} (string), the text searched for, which follows typing and can be set by a script; {placeholder} (string), shown while it\'s empty. A row shows if any shown column contains criteria, ignoring case.',
        '{widths} (container) — a column\'s width in pixels, by its name (optional). The last column fills the rest.',
        '{selected} (alias) — kept by the table, pointing at the selected row (blank for none). Point it at a row to select that row.',
        '{on_select} (script) — run when the selected row changes.',
        '{on_open} (script) — run when a row is opened: double-click, Enter, or open.',
        '{shown_count} (integer) — how many rows are shown. Kept by the table: read it (or bind a label to it), don\'t set it.',
        '{stretch} (boolean) — take the panel\'s leftover space.',
        '{visible} (boolean) — shown? Missing means true.'
      ],
      :messages => [
        'reload — Read the rows again from data, after a change inside a row (which the table doesn\'t follow). shown_count follows.',
        'sort {column} — Sort by a column (its name in headers), as clicking its heading does: again to reverse.',
        'open — Open the selected row, as a double-click does: on_open runs. Nothing with no row selected.',
        'hide — Hide the table.',
        'show — Show it again.'
      ],
      :errors => [
        "Could not sort {table}: '{column}' is not one of its columns.",
        'A warning for a cells child ({table}: cells is not used on the desktop; shape the data when the rows are made.)'
      ],
      :notes => 'The table follows data: pointing it somewhere new, or adding to or removing from an array it points to, reloads the rows. ' \
                'A change inside a row is not followed: tell the table to reload. ' \
                'Sorting is the table\'s own order, never the data\'s; blanks go last both ways, numbers sort as numbers. ' \
                'The selection stays on the same row across a reload or a sort (selected is pointed at its new path); ' \
                'the table never moves it by itself: when its row is removed, it is cleared and on_select runs. ' \
                'In the search box, Down moves into the rows; Enter does too, selecting the first row if none is selected. ' \
                'A row hidden by the search is no longer selected. A criteria that is an alias is not followed. ' \
                'shown_count is made, if missing, as the window starts to open, before anything is built, so a label bound to it from anywhere in the window finds it.',
      :examples => <<~EXAMPLES.strip
        books [window] :
          content [panel] :
            elements [can] :
              table [table_view] :
                data [alias] : books_data.all
                stretch [bool] : true
                filter [can] :
                  criteria [string] :
                  placeholder [string] : Search…
                selected [alias] :
                headers [can] :
                  title : Title
                  author : Author
                widths [can] :
                  title [int] : 320
                on_open [script] :
                  show books.content.elements.table.selected.title
              count [label] :
                text [alias] : books.content.elements.table.shown_count
      EXAMPLES
    }
  end

end
