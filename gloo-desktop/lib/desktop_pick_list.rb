# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What's going on in a [picker]'s open list: the search, the row
# highlighted, and what's ticked. No gloo objects and no toolkit: the
# picker makes one when its list opens, and the backend's window shows
# it and tells it what a person does. Nothing reaches the picker's value
# until the window finishes.
#
# With several, those picked when it opened come first while there's no
# search. They keep their places as rows are ticked, so nothing moves
# under the person. A picked value that isn't an option is a row too, at
# the top, so it can be kept or removed.
#

class DesktopPickList

  TICK = '✓'.freeze

  # The position of the highlighted row, or nil when no row is shown.
  attr_reader :highlight

  #
  # Set up the list: the options ([ text shown, value stored ] each), the
  # values picked now, and whether several can be picked.
  #
  def initialize( options, picked, several )
    @several = several
    @ticked = picked.dup
    unlisted = picked - options.map( &:last )
    @entries = unlisted.map { |v| [ v, v ] } + options
    first = @entries.select { |e| picked.include?( e.last ) }.sort_by { |e| picked.index( e.last ) }
    @picked_first = several ? first + ( @entries - first ) : @entries
    search( '' )
    @highlight = @shown.index { |e| picked.include?( e.last ) } || @highlight
  end

  #
  # Can several be picked?
  #
  def several?
    return @several
  end

  #
  # Search: show the entries with the text anywhere in them, ignoring
  # case (all, for blank), and highlight the first.
  #
  def search( text )
    text = text.to_s.strip.downcase
    @shown = text.empty? ? @picked_first : @entries.select { |e| e.first.downcase.include?( text ) }
    @highlight = @shown.empty? ? nil : 0
  end

  #
  # The rows shown, each a list of its columns' text: a tick, with
  # several, then the text.
  #
  def rows
    return @shown.map { |text, _value| [ text ] } unless @several

    return @shown.map { |text, value| [ @ticked.include?( value ) ? TICK : '', text ] }
  end

  #
  # Highlight the row at a position, kept within the rows shown.
  #
  def highlight=( index )
    @highlight = @shown.empty? ? nil : index.clamp( 0, @shown.size - 1 )
  end

  #
  # Move the highlight down some rows (up, for a negative number).
  #
  def move( count )
    self.highlight = @highlight + count if @highlight
  end

  #
  # Choose the highlighted row (Enter, or a double-click). With several,
  # it's ticked, or unticked; otherwise it's the one picked. True if
  # that finishes.
  #
  def choose
    return false unless @highlight

    value = @shown[ @highlight ].last
    unless @several
      @ticked = [ value ]
      return true
    end

    @ticked.include?( value ) ? @ticked.delete( value ) : @ticked << value
    return false
  end

  #
  # Clear what's picked. True if that finishes: with several, more can
  # be ticked.
  #
  def clear
    @ticked = []
    return !@several
  end

  #
  # The values picked if it's finished now (OK), in the order picked:
  # those ticked, or for just one, the highlighted row's. Nil if there's
  # no row to pick, which changes nothing.
  #
  def finished
    return @ticked.dup if @several

    return @highlight ? [ @shown[ @highlight ].last ] : nil
  end

  #
  # The values picked so far.
  #
  def picked
    return @ticked.dup
  end

end
