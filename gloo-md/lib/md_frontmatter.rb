# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The text of a Markdown file with YAML frontmatter, and how to change
# some of its fields without touching the others. Used by md_doc.
#
# YAML's own writer makes all of the text again, in its own style, so a
# file would lose its quotes, comments and blank fields every time it's
# written. Here each field keeps its lines, and only the ones whose
# value is different get new ones. The parser says which lines a field
# is on.
#
require 'yaml'
require 'date'

class MdFrontmatter

  # The frontmatter: between --- lines, at the very start of the file.
  # Its parts: the first ---, the YAML, the second --- and the body.
  PARTS = /\A(---[ \t]*\r?\n)(.*?\n)??(---[ \t]*(?:\r?\n|\z))(.*)\z/m

  # A line, by what YAML counts as the end of one, so that the parser's
  # line numbers fit.
  LINE = /[^\r\n\u0085\u2028\u2029]*(?:\r\n|[\r\n\u0085\u2028\u2029])|[^\r\n\u0085\u2028\u2029]+\z/

  # Block text that keeps the blank lines after it (|+ or >+).
  KEEPS_BLANKS = /\A[^\n]*[|>]\d*\+/

  # YAML's writer turns any character above this into a code
  # (\U0001F6B9 for an emoji).
  LAST_PLAIN_CHAR = 0xFFFF

  # Characters with no meaning of their own (Unicode's private use).
  STAND_INS = ( 0xE000..0xF8FF ).freeze

  # Text that ends in blank lines. In a block (|+), they'd run into the
  # lines after the field.
  ENDS_BLANK = /(\A|\n)\n\z/

  LIST_INDENT = 2
  LINK = '[['.freeze

  # One field: its key, where its lines start and end (the end isn't
  # included), and the parser's nodes for its key and value.
  Field = Struct.new( :key, :from, :to, :key_node, :node )

  # The frontmatter's YAML (nil if the file has none), and the body.
  attr_reader :yaml, :body


  #
  # Set up with the content of a file (blank for a new one).
  #
  def initialize( content )
    parts = PARTS.match( content )
    @opening, @yaml, @closing, @body = parts ? parts.captures : [ nil, nil, nil, content ]
    @yaml ||= '' if parts
  end

  #
  # The data in some YAML, dates and times too. Nil if there's none.
  #
  def self.load( yaml )
    return YAML.safe_load( yaml, permitted_classes: [ Date, Time ] )
  end

  #
  # The content of the file with this data and body. old is the data as
  # it is in the file: a field that's the same keeps its lines. Nil if
  # the result wouldn't read back as the data.
  #
  def content_with( data, old, body )
    data = tidy( data, old )
    return body if data.empty? && @yaml.nil?

    yaml = changed_yaml( data, old )
    closing = @closing || "---\n"
    closing = "#{closing}\n" unless closing.end_with?( "\n" ) || body.empty?
    content = "#{@opening || "---\n"}#{yaml}#{closing}#{body}"
    return reads_back?( content, data, body ) ? content : nil
  end


  private

  # ---------------------------------------------------------------------
  #    Comparing
  # ---------------------------------------------------------------------

  #
  # The data to write: blank text is no value (page:), unless the file
  # has it as text (page: ''), and so is an empty list or block where the
  # file has no value. Times are in UTC. Text is copied, as the writer
  # would make the same object twice into a reference (*1).
  #
  def tidy( value, old )
    return nil if old.nil? && value.respond_to?( :empty? ) && value.empty? && !value.is_a?( Array )

    case value
    when Hash
      before = old.is_a?( Hash ) ? old : {}
      value.to_h { |k, v| [ k, tidy_field( v, before, k ) ] }
    when Array
      before = old.is_a?( Array ) ? old : []
      value.each_with_index.map { |v, i| tidy( v, before[ i ] ) }
    when Time then value.getutc
    when String then value.empty? && old != '' ? nil : value.dup
    else value
    end
  end

  #
  # A field's value to write. One the file has with no value could be
  # of any type: an empty list is still no value, and text is what YAML
  # would take it for (favorite: true, page: 12).
  #
  def tidy_field( value, before, key )
    return tidy( value, before[ key ] ) unless before.key?( key ) && before[ key ].nil?
    return nil if value == []

    return value.is_a?( String ) ? typed( value ) : tidy( value, nil )
  end

  #
  # Text as a boolean, number, date or time, if it reads as one and back
  # as the same text (007 doesn't); otherwise the text.
  #
  def typed( text )
    return nil if text.empty?

    value = self.class.load( text )
    typed = Gloo::Convert::DataTree.value_kind( value ) && Gloo::Convert::DataTree.text_of( value ) == text
    return typed ? value : text.dup
  rescue Psych::Exception
    return text.dup
  end

  #
  # Are two values written the same? (1 and 1.0 aren't.)
  #
  def same?( one, other )
    return one.to_yaml == other.to_yaml
  end

  #
  # Does the new content read as the data and body it was made from?
  #
  def reads_back?( content, data, body )
    again = MdFrontmatter.new( content )
    return false unless again.yaml && again.body == body

    return same?( in_utc( self.class.load( again.yaml ) || {} ), data )
  rescue Psych::Exception
    return false
  end

  #
  # The data with its times in UTC, as tidy has them.
  #
  def in_utc( data )
    case data
    when Hash then data.transform_values { |v| in_utc( v ) }
    when Array then data.map { |v| in_utc( v ) }
    when Time then data.getutc
    else data
    end
  end


  # ---------------------------------------------------------------------
  #    Replacing fields
  # ---------------------------------------------------------------------

  #
  # The YAML, with new lines for the fields that changed, and new fields
  # at the end.
  #
  def changed_yaml( data, old )
    lines = @yaml.to_s.scan( LINE )
    root = root_node
    # All on one line ({a: 1, b: 2}): there are no lines to keep.
    if root && root.style == Psych::Nodes::Mapping::FLOW
      return same?( in_utc( old ), data ) ? @yaml : data.map { |k, v| field_text( k, v ) }.join
    end

    fields = fields_of( root, old, lines )
    added = data.reject { |k, _| fields.any? { |f| f.key == k } }
    changed = fields.reject { |f| same?( in_utc( old[ f.key ] ), data[ f.key ] ) }
    # From the last, so the line numbers of the others still fit.
    changed.sort_by( &:from ).reverse_each { |f| replace( f, data[ f.key ], lines ) }
    return ( lines + added.map { |k, v| field_text( k, v ) } ).join
  end

  #
  # The parser's node for all the fields, or nil if there are none.
  #
  def root_node
    root = @yaml && Psych.parse( @yaml )
    root = root.root if root
    return root.is_a?( Psych::Nodes::Mapping ) ? root : nil
  end

  #
  # The fields in the file, each with its key as it is in the data. If a
  # key is there twice, the last one counts, as it does when it's read.
  #
  def fields_of( root, old, lines )
    return [] unless root

    pairs = root.children.each_slice( 2 ).to_a
    unless pairs.size == old.size
      pairs = old.keys.filter_map { |k| pairs.reverse.find { |key, _| key.respond_to?( :value ) && key.value == k.to_s } }
    end
    return old.keys.zip( pairs ).filter_map do |key, ( key_node, node )|
      Field.new( key, key_node.start_line, end_of( key_node, node, lines ), key_node, node ) if key_node
    end
  end

  #
  # The line after a field's last. Blank lines and comments after it
  # aren't its own, so they stay when it changes.
  #
  def end_of( key_node, node, lines )
    last = node.end_column.zero? ? node.end_line : node.end_line + 1
    last = last.clamp( key_node.start_line + 1, lines.size )
    return last if lines[ key_node.start_line ].match?( KEEPS_BLANKS ) && block_text?( node )

    extra = block_text?( node ) ? /\A\s*\z/ : /\A\s*(#.*)?\s*\z/
    last -= 1 while last > key_node.start_line + 1 && lines[ last - 1 ].match?( extra )
    return last
  end

  #
  # Is the value text in a block (| or >)?
  #
  def block_text?( node )
    return node.is_a?( Psych::Nodes::Scalar ) &&
      [ Psych::Nodes::Scalar::LITERAL, Psych::Nodes::Scalar::FOLDED ].include?( node.style )
  end

  #
  # Give a field its new lines, keeping its indent, its comment and the
  # file's line endings.
  #
  def replace( field, value, lines )
    text = field_text( field.key, value, field.node )
    comment = comment_after( field, lines )
    text = "#{text.chomp}#{comment}\n" if comment && text.count( "\n" ) == 1
    indent = ' ' * field.key_node.start_column
    text = text.gsub( /^(?=[^\n])/, indent ) unless indent.empty?
    text = text.gsub( "\n", "\r\n" ) if lines[ field.from ].end_with?( "\r\n" )
    lines[ field.from...field.to ] = [ text ]
  end

  #
  # The comment at the end of a one-line field, with the space before
  # it, or nil.
  #
  def comment_after( field, lines )
    node = field.node
    return nil unless node.is_a?( Psych::Nodes::Scalar ) && !block_text?( node )
    return nil unless node.end_line == field.from

    return lines[ field.from ][ node.end_column.. ].to_s[ /\A\s+#[^\r\n]*/ ]
  end


  # ---------------------------------------------------------------------
  #    Writing a field
  # ---------------------------------------------------------------------

  #
  # The text of one field. node is its value in the file, if it's there:
  # its quotes, or a list on one line ([a, b]), are kept.
  #
  def field_text( key, value, node = nil )
    return with_plain_chars( { key => value } ) do |field|
      builder = Psych::Visitors::YAMLTree.create( {} )
      builder << field
      new_node = builder.tree.children.first.root.children.last
      keep_style( new_node, node )
      text = builder.tree.yaml( nil, line_width: -1 ).sub( /\A---\s/, '' )
      text = text.gsub( /(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d)\.0+ Z$/, '\1' )
      # The writer may leave a space after the colon of a blank field.
      text = "#{text.rstrip}\n" if value.nil?
      indent_list( text, new_node, node )
    end
  end

  #
  # Write a new value in the old one's style, and links in double
  # quotes, as Obsidian has them.
  #
  def keep_style( new_node, node )
    quote_links( new_node )
    if new_node.is_a?( Psych::Nodes::Sequence )
      flow = node.is_a?( Psych::Nodes::Sequence ) && node.style == Psych::Nodes::Sequence::FLOW
      new_node.style = Psych::Nodes::Sequence::FLOW if flow && node.children.any?
    elsif new_node.is_a?( Psych::Nodes::Scalar ) && node.is_a?( Psych::Nodes::Scalar ) && text_node?( new_node )
      quoted = [ Psych::Nodes::Scalar::DOUBLE_QUOTED, Psych::Nodes::Scalar::SINGLE_QUOTED ].include?( node.style )
      new_node.style = node.style if quoted && !new_node.value.include?( "\n" )
    end
  end

  #
  # Put the links in a value in double quotes, and text that ends in
  # blank lines.
  #
  def quote_links( node )
    if node.is_a?( Psych::Nodes::Scalar )
      link = node.value.start_with?( LINK ) && !node.value.include?( "\n" )
      node.style = Psych::Nodes::Scalar::DOUBLE_QUOTED if link || node.value.match?( ENDS_BLANK )
    else
      node.children.to_a.each { |child| quote_links( child ) }
    end
  end

  #
  # Is this new value text? (A number, a date or no value isn't, and
  # quotes would make it text.)
  #
  def text_node?( node )
    return node.quoted || self.class.load( node.value ).is_a?( String )
  rescue Psych::Exception
    return true
  end

  #
  # Indent a list's items as they were in the file, or as its other
  # lists are; two spaces if there are none.
  #
  def indent_list( text, new_node, node )
    return text unless new_node.is_a?( Psych::Nodes::Sequence ) && text.include?( "\n-" )

    first, rest = text.split( "\n", 2 )
    return "#{first}\n#{rest.gsub( /^(?=[^\n])/, ' ' * list_indent( node ) )}"
  end

  #
  # How far a list's items are indented from its key.
  #
  def list_indent( node )
    lists = [ node ] + ( root_node&.children || [] )
    list = lists.find { |n| n.is_a?( Psych::Nodes::Sequence ) && n.style != Psych::Nodes::Sequence::FLOW && n.children.any? }
    return LIST_INDENT unless list

    return list.start_column - root_node.children.first.start_column
  end

  #
  # Write data with the characters that the writer would turn into codes
  # (emoji): others stand in for them while the block writes it.
  #
  def with_plain_chars( data )
    text = data.to_s
    special = text.each_char.select { |c| c.ord > LAST_PLAIN_CHAR }.uniq
    return yield( data ) if special.empty?

    free = STAND_INS.lazy.map { |code| [ code ].pack( 'U' ) }.reject { |c| text.include?( c ) }
    stand_ins = special.zip( free.first( special.size ) ).to_h
    written = yield( swap( data, stand_ins ) )
    return written.gsub( Regexp.union( stand_ins.values ), stand_ins.invert )
  end

  #
  # The data with each of these characters swapped, in all its text.
  #
  def swap( data, chars )
    case data
    when Hash then data.to_h { |k, v| [ swap( k, chars ), swap( v, chars ) ] }
    when Array then data.map { |v| swap( v, chars ) }
    when String then data.gsub( Regexp.union( chars.keys ), chars )
    else data
    end
  end

end
