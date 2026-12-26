# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What a [document] does with changes: knows it has some, checks them,
# saves them with the app's on_write, puts them back, and asks before
# losing them. Included in DesktopDocument.
#
# data is what gets saved, so any difference in it is a change, whoever
# made it. It's compared with a copy taken as the window opens, and
# again after each save. Anything only shown (a total) belongs beside
# data, not in it.
#
# Saving: the required inputs and on_validate first. Any problem, or an
# error in on_write, is shown in a message box, and the document stays
# as it is: changed, and open.
#
# A document with no on_write can't be saved, so nothing asks about its
# changes.
#

module DesktopSaving

  ON_VALIDATE = 'on_validate'.freeze
  ON_WRITE = 'on_write'.freeze

  NOT_OPEN_TO_ERR = "Could not %s %s: it isn't an open document.".freeze
  NO_ON_WRITE_ERR = 'Could not save %s: it has no on_write script.'.freeze
  SAVE_FAILED_TITLE = 'Could not save %s'.freeze
  NOT_VALID = "It isn't valid.".freeze
  CLOSE_QUESTION = 'Save changes to %s?'.freeze
  CLOSE_TEXT = "Your changes will be lost if you don't save them.".freeze
  REVERT_QUESTION = 'Revert %s to the last saved version?'.freeze
  REVERT_TEXT = 'Your changes will be lost.'.freeze
  CLOSE_BUTTONS = { save: 'Save', discard: "Don't Save", cancel: 'Cancel' }.freeze
  REVERT_BUTTONS = { revert: 'Revert', cancel: 'Cancel' }.freeze


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Does the document have unsaved changes? It is true or false.
  #
  def msg_dirty?
    return @engine.heap.it.set_to( changed? )
  end

  #
  # Save the document. It is true, or false if it wasn't saved.
  #
  def msg_save
    return failed( format( NOT_OPEN_TO_ERR, 'save', pn ) ) unless open_document?
    return failed( format( NO_ON_WRITE_ERR, pn ) ) unless can_save?

    save
  end

  #
  # Put the data back as it was last read or saved, without asking.
  #
  def msg_revert
    return failed( format( NOT_OPEN_TO_ERR, 'revert', pn ) ) unless open_document?

    revert
  end


  # ---------------------------------------------------------------------
  #    Changes
  # ---------------------------------------------------------------------

  #
  # Is this a document whose window is open?
  #
  def open_document?
    return copy? && window&.open? == true
  end

  #
  # What it's called in messages: its window's title.
  #
  def display_name
    return window&.title_value || name
  end

  #
  # The data as it is now is what's saved: remember it.
  #
  def remember_saved
    data = find_child( DesktopDocument::DATA )
    @saved = data && @engine.without_sync { data.copy }
    show_changed
  end

  #
  # Is the data different from what was last read or saved?
  #
  def changed?
    data = find_child( DesktopDocument::DATA )
    return false unless @saved && data

    return !same?( @saved, data )
  end

  #
  # Is there a script to save it with?
  #
  def can_save?
    script = find_child( ON_WRITE )
    return !script.nil? && script.respond_to?( :line_count ) && script.line_count.positive?
  end

  #
  # Are there changes that would be lost, but could be saved?
  #
  def unsaved?
    return can_save? && changed?
  end

  #
  # Show whether it's changed: the window's mark, and the Save and
  # Revert menu items.
  #
  def show_changed
    now = unsaved?
    window.view.update( modified: now ) if window&.view && now != @shown_changed
    @shown_changed = now
    DesktopApp.running( @engine )&.refresh_save_items
  end


  # ---------------------------------------------------------------------
  #    Saving
  # ---------------------------------------------------------------------

  #
  # Check the data, then save it with on_write. True if it was saved. If
  # not, a message box has said why, and it's still changed. It is set
  # the same.
  #
  def save
    return false if @saving

    @saving = true
    window.finish_entries
    saved = valid? && written?
    remember_saved if saved
    @engine.heap.it.set_to saved
    return saved
  ensure
    @saving = false
  end

  #
  # Put the data back as it was last read or saved.
  #
  def revert
    window.finish_entries
    data = find_child( DesktopDocument::DATA )
    restore( @saved, data ) if @saved && data
    show_changed
  end


  # ---------------------------------------------------------------------
  #    Asking
  # ---------------------------------------------------------------------

  #
  # Can the window close now? If not, the person is asked, and it closes
  # once they've saved, or chosen not to.
  #
  def may_close?
    window.finish_entries
    return true unless unsaved? && DesktopApp.running( @engine )

    ask_to_save { |go_on| window.close_window( force: true ) if go_on }
    return false
  end

  #
  # Ask whether to save the changes. The block is given true if they
  # were saved, or aren't wanted; false for Cancel, or a failed save.
  #
  def ask_to_save
    desktop = DesktopApp.running( @engine )
    question = format( CLOSE_QUESTION, display_name )
    desktop.backend.ask( window.view, question, CLOSE_TEXT, CLOSE_BUTTONS ) do |answer|
      yield( answer == :discard || ( answer == :save && ( !open_document? || save ) ) )
    end
  end

  #
  # Ask before reverting (the menu's Revert).
  #
  def ask_to_revert
    desktop = DesktopApp.running( @engine )
    question = format( REVERT_QUESTION, display_name )
    desktop.backend.ask( window.view, question, REVERT_TEXT, REVERT_BUTTONS ) do |answer|
      revert if answer == :revert && open_document?
    end
  end


  private

  #
  # Is it fit to save? If not, a message box lists what's wrong: every
  # blank required input, and what on_validate returned. The first blank
  # one gets the focus. An error in on_validate is a failed save too.
  #
  def valid?
    blank = window.controls.select { |c| c.is_a?( DesktopInput ) && c.missing? }
    problems = blank.map( &:missing_text )
    problem, error = ask_on_validate
    problems << ( error || problem ) if error || problem
    return true if problems.empty?

    say_not_saved problems.join( "\n" )
    blank.first&.view&.focus
    return false
  end

  #
  # Run on_validate. Gives what it returned that's wrong (nil if
  # nothing), and the error it had, if it had one.
  #
  def ask_on_validate
    script = find_child( ON_VALIDATE )
    return nil, nil unless script

    error = first_error { run_desktop_script ON_VALIDATE }
    return nil, error if error
    return nil, nil unless script.respond_to?( :returned? ) && script.returned?

    answer = @engine.heap.it.value
    return NOT_VALID, nil if answer == false
    return nil, nil if answer == true || answer.to_s.strip.empty?

    return answer.to_s.strip, nil
  end

  #
  # Run on_write. True if it had no error; if it did, a message box says
  # why.
  #
  def written?
    error = first_error { run_desktop_script ON_WRITE }
    return true unless error

    say_not_saved error
    return false
  end

  #
  # A message box: it wasn't saved, and why.
  #
  def say_not_saved( why )
    title = format( SAVE_FAILED_TITLE, display_name )
    DesktopApp.running( @engine )&.backend&.show_message( title, why )
  end

  #
  # Do two objects hold the same? Their values, and their children, in
  # order.
  #
  def same?( one, other )
    return false unless value_of( one ) == value_of( other )
    return false unless one.children.size == other.children.size

    return one.children.zip( other.children ).all? { |a, b| a.name == b.name && same?( a, b ) }
  end

  #
  # A value to compare. Blank is the same however it's held, and for a
  # boolean, so is false (an unticked box).
  #
  def value_of( obj )
    value = obj.value
    return Gloo::Objs::Boolean.coerse_to_bool( value ) == true if obj.is_a?( Gloo::Objs::Boolean )

    return value.nil? ? '' : value
  end

  #
  # Make an object hold what its saved copy does. Objects that are still
  # there are kept, as controls point to them; a list that's different
  # gets new items.
  #
  def restore( from, to )
    return if same?( from, to )
    return restore_items( from, to ) if to.appends_children?

    to.value = Gloo::Core::Obj.copy_value( from.value ) unless value_of( from ) == value_of( to )
    return if from.children.empty? && to.children.empty?

    restore_children( from, to )
    @engine.value_changed( to )
  end

  #
  # The children of a container, in their saved order: added ones go,
  # and removed ones come back.
  #
  def restore_children( from, to )
    kept = from.children.map { |child| to.children.find { |c| c.name == child.name } }
    ( to.children - kept.compact ).each { |extra| @engine.heap.unload( extra ) }
    from.children.zip( kept ).each { |child, mine| mine ? restore( child, mine ) : to.add_child( child.copy ) }
    order = from.children.map( &:name )
    to.children.sort_by! { |c| order.index( c.name ) }
  end

  #
  # The items of an array, all new, announced once.
  #
  def restore_items( from, to )
    to.changing_list do
      to.children.dup.each { |item| @engine.heap.unload( item ) }
      from.children.each { |item| to.add_child( item.copy ) }
    end
  end

end
