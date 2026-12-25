# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Binding by name: a control in a [document]'s window with
# `bind : title` shows, and changes, that document's data.title. As the
# window opens, the control's own setting for it (an input's value, a
# table's data, a label's text) becomes an alias to the data, and
# everything that already follows an alias does the rest
# (DesktopBindings, DesktopInput). The window is in a copy of the
# document, so the alias is never in the app's files.
#
# Included in every control and in [window] (bind_title).
#

module DesktopBinding

  BIND = 'bind'.freeze

  NO_DOCUMENT_WARN = '%s: %s only works in a document\'s window.'.freeze
  NO_DATA_WARN = "%s: '%s' is not in its document's data, so it shows blank.".freeze
  CANNOT_BIND_WARN = '%s: a %s has nothing to bind.'.freeze

  #
  # Bind the control to its document's data, if it has a bind. Its
  # class's BOUND is the setting bound.
  #
  def bind_to_data
    return if find_child_value( BIND ).to_s.strip.empty?
    unless self.class.const_defined?( :BOUND )
      return @engine.warn( format( CANNOT_BIND_WARN, pn, type_display ) )
    end

    point_at_data( BIND, self.class::BOUND )
  end


  private

  #
  # The name in the from setting (bind) is one of the document's data:
  # make the setting an alias to it. Warns if there's no such data.
  #
  def point_at_data( from, setting )
    name = find_child_value( from ).to_s.strip
    return if name.empty?

    document = own_document
    return @engine.warn( format( NO_DOCUMENT_WARN, pn, from ) ) unless document

    path = "#{document.pn}.#{DesktopDocument::DATA}.#{name}"
    return @engine.warn( format( NO_DATA_WARN, pn, name ) ) unless Gloo::Core::Pn.new( @engine, path ).resolve

    old = children.find { |c| c.name.casecmp?( setting ) }
    @engine.heap.unload( old ) if old
    @engine.factory.create( { :name => setting, :type => Gloo::Objs::Alias.typename, :value => path, :parent => self } )
  end

  #
  # The document it's in, or nil.
  #
  def own_document
    o = parent
    o = o.parent while o && !o.is_a?( DesktopDocument )
    return o
  end

end
